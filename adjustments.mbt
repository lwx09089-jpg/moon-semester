///|
/// Holiday / make-up class adjustments （调休/停课） and reporting.
///
/// Chinese universities publish per-semester notices such as
/// "10月1日-7日放假，9月28日（周日）补10月2日（周四）的课".
/// That is data, not a database this library should hard-code:
/// callers pass the cancelled dates and the make-up moves, and
/// expansion applies them. A make-up move wins over cancellation
/// of its source date; the moved session keeps its teaching-week
/// number and clock time, but takes the weekday of the new date.

///|
/// One make-up move: sessions originally on `from_date` are held
/// on `to_date` instead （补课）.
#derive(Eq, Debug)
pub(all) struct Makeup {
  from_date : Date
  to_date : Date
}

///|
/// A set of schedule adjustments for one semester.
#derive(Eq, Debug)
pub(all) struct ScheduleAdjustment {
  cancelled : Array[Date]
  makeups : Array[Makeup]
}

///|
/// Two concrete sessions that collide on the same date with
/// overlapping clock times. Unlike `Conflict` (recurring level),
/// this catches collisions created by make-up moves.
#derive(Eq, Debug)
pub(all) struct EventConflict {
  first : String
  second : String
  date : Date
  start : TimeOfDay
  finish : TimeOfDay
}

///|
pub fn make_makeup(from_date : Date, to_date : Date) -> Makeup {
  Makeup::{ from_date, to_date, }
}

///|
pub fn make_adjustment(
  cancelled : Array[Date],
  makeups : Array[Makeup],
) -> ScheduleAdjustment {
  ScheduleAdjustment::{ cancelled, makeups, }
}

///|
/// No adjustments: plain expansion.
pub fn no_adjustment() -> ScheduleAdjustment {
  ScheduleAdjustment::{ cancelled: [], makeups: [], }
}

///|
fn date_eq(a : Date, b : Date) -> Bool {
  a.year == b.year && a.month == b.month && a.day == b.day
}

///|
/// Serial day number (Howard Hinnant's days-from-civil), so date
/// differences and weekdays are O(1) and exact across leap years.
pub fn date_to_serial(date : Date) -> Int32 {
  let y = if date.month <= 2 { date.year - 1 } else { date.year }
  let era = (if y >= 0 { y } else { y - 399 }) / 400
  let yoe = y - era * 400
  let mp = if date.month > 2 { date.month - 3 } else { date.month + 9 }
  let doy = (153 * mp + 2) / 5 + date.day - 1
  let doe = yoe * 365 + yoe / 4 - yoe / 100 + doy
  era * 146097 + doe - 719468
}

///|
/// Signed days from `a` to `b` (positive when `b` is later).
pub fn days_between(a : Date, b : Date) -> Int32 {
  date_to_serial(b) - date_to_serial(a)
}

///|
/// Absolute weekday (1=Monday .. 7=Sunday) of a date.
/// Serial day 0 is 1970-01-01, a Thursday.
pub fn weekday_absolute(date : Date) -> Int32 {
  let rem = (date_to_serial(date) % 7 + 7) % 7
  // rem 0 = Thursday(4), 1 = Friday(5), ..., 4 = Monday(1)
  (rem + 3) % 7 + 1
}

///|
/// Weekday (1=Monday .. 7=Sunday) of a date, given the Monday of
/// teaching week 1 as reference.
pub fn weekday_of(date : Date, first_monday : Date) -> Int32 {
  let diff = days_between(first_monday, date)
  let rem = (diff % 7 + 7) % 7
  rem + 1
}

///|
/// Validate an adjustment set: real dates, no duplicate make-up
/// sources, and a make-up target must not itself be cancelled.
pub fn validate_adjustment(
  adjustment : ScheduleAdjustment,
) -> Result[Unit, ParseError] {
  let mut i = 0
  while i < adjustment.cancelled.length() {
    if !is_valid_date(adjustment.cancelled[i]) {
      return Err(parse_error("invalid cancelled date", i))
    }
    i = i + 1
  }
  let mut j = 0
  while j < adjustment.makeups.length() {
    let m = adjustment.makeups[j]
    if !is_valid_date(m.from_date) || !is_valid_date(m.to_date) {
      return Err(parse_error("invalid make-up date", j))
    }
    if date_eq(m.from_date, m.to_date) {
      return Err(parse_error("make-up target equals source date", j))
    }
    let mut k = 0
    while k < adjustment.makeups.length() {
      if k != j && date_eq(adjustment.makeups[k].from_date, m.from_date) {
        return Err(parse_error("duplicate make-up source date", j))
      }
      k = k + 1
    }
    let mut c = 0
    while c < adjustment.cancelled.length() {
      if date_eq(adjustment.cancelled[c], m.to_date) {
        return Err(parse_error("make-up target is a cancelled date", j))
      }
      c = c + 1
    }
    j = j + 1
  }
  Ok(())
}

///|
fn apply_adjustment(
  events : Array[Event],
  first_monday : Date,
  adjustment : ScheduleAdjustment,
) -> Array[Event] {
  let out : Array[Event] = []
  let mut i = 0
  while i < events.length() {
    let event = events[i]
    let mut moved : Date? = None
    let mut j = 0
    while j < adjustment.makeups.length() {
      if date_eq(adjustment.makeups[j].from_date, event.date) {
        moved = Some(adjustment.makeups[j].to_date)
      }
      j = j + 1
    }
    match moved {
      Some(to_date) =>
        out.push(Event::{
          course_name: event.course_name,
          teacher: event.teacher,
          location: event.location,
          week: event.week,
          weekday: weekday_of(to_date, first_monday),
          date: to_date,
          start: event.start,
          finish: event.finish,
        })
      None => {
        let mut cancelled = false
        let mut c = 0
        while c < adjustment.cancelled.length() {
          if date_eq(adjustment.cancelled[c], event.date) {
            cancelled = true
          }
          c = c + 1
        }
        if !cancelled {
          out.push(event)
        }
      }
    }
    i = i + 1
  }
  out
}

///|
/// Expand one course applying holiday cancellations and make-up
/// moves. Sessions on cancelled dates are dropped; sessions on a
/// make-up source date move to the target date.
pub fn expand_course_adjusted(
  course : Course,
  first_monday : Date,
  periods : Array[PeriodTime],
  adjustment : ScheduleAdjustment,
) -> Result[Array[Event], ParseError] {
  match validate_adjustment(adjustment) {
    Err(e) => Err(e)
    Ok(_) =>
      match expand_course(course, first_monday, periods) {
        Err(e) => Err(e)
        Ok(events) => Ok(apply_adjustment(events, first_monday, adjustment))
      }
  }
}

///|
/// Expand several courses with adjustments, sorted by date/time.
/// Use `find_event_conflicts` afterwards: a make-up move can push
/// a session into another course that never conflicted before.
pub fn expand_courses_adjusted(
  courses : Array[Course],
  first_monday : Date,
  periods : Array[PeriodTime],
  adjustment : ScheduleAdjustment,
) -> Result[Array[Event], ParseError] {
  match validate_adjustment(adjustment) {
    Err(e) => Err(e)
    Ok(_) =>
      match expand_courses(courses, first_monday, periods) {
        Err(e) => Err(e)
        Ok(events) => {
          let adjusted = apply_adjustment(events, first_monday, adjustment)
          sort_events(adjusted)
          Ok(adjusted)
        }
      }
  }
}

///|
/// Concrete-session conflicts: same date, overlapping clock time.
/// This is the check that matters after 调休 moves.
pub fn find_event_conflicts(events : Array[Event]) -> Array[EventConflict] {
  let conflicts : Array[EventConflict] = []
  let mut i = 0
  while i < events.length() {
    let mut j = i + 1
    while j < events.length() {
      let a = events[i]
      let b = events[j]
      let a_start = a.start.hour * 60 + a.start.minute
      let a_finish = a.finish.hour * 60 + a.finish.minute
      let b_start = b.start.hour * 60 + b.start.minute
      let b_finish = b.finish.hour * 60 + b.finish.minute
      if date_eq(a.date, b.date) && a_start < b_finish && b_start < a_finish {
        conflicts.push(EventConflict::{
          first: a.course_name,
          second: b.course_name,
          date: a.date,
          start: if a_start > b_start {
            a.start
          } else {
            b.start
          },
          finish: if a_finish < b_finish {
            a.finish
          } else {
            b.finish
          },
        })
      }
      j = j + 1
    }
    i = i + 1
  }
  conflicts
}

///|
fn weekday_name(weekday : Int32) -> String {
  match weekday {
    1 => "周一"
    2 => "周二"
    3 => "周三"
    4 => "周四"
    5 => "周五"
    6 => "周六"
    7 => "周日"
    _ => "周?"
  }
}

///|
/// Human-readable conflict report with concrete dates, e.g.
/// "程序设计 与 实验课：周四 第5-8周（2026-10-08、2026-10-15…）".
/// Returns "无冲突" when the list is empty.
pub fn format_conflict_report(
  conflicts : Array[Conflict],
  first_monday : Date,
) -> String {
  if conflicts.length() == 0 {
    return "无冲突"
  }
  let buf = StringBuilder()
  let mut i = 0
  while i < conflicts.length() {
    let c = conflicts[i]
    if i > 0 {
      buf.write_string("\n")
    }
    buf.write_string(
      "\{c.first} 与 \{c.second}：\{weekday_name(c.weekday)} 冲突周次 ",
    )
    let mut w = 0
    while w < c.weeks.length() {
      if w > 0 {
        buf.write_string("、")
      }
      let date = date_add_days(
        first_monday,
        (c.weeks[w] - 1) * 7 + (c.weekday - 1),
      )
      buf.write_string("第\{c.weeks[w]}周(\{date_to_string(date)})")
      w = w + 1
    }
    i = i + 1
  }
  buf.to_string()
}

///|
/// Human-readable report for concrete-session conflicts
/// (typically created by make-up moves).
pub fn format_event_conflict_report(conflicts : Array[EventConflict]) -> String {
  if conflicts.length() == 0 {
    return "无冲突"
  }
  let buf = StringBuilder()
  let mut i = 0
  while i < conflicts.length() {
    let c = conflicts[i]
    if i > 0 {
      buf.write_string("\n")
    }
    buf.write_string(
      "\{date_to_string(c.date)} \{time_to_string(c.start)}-\{time_to_string(c.finish)} \{c.first} 与 \{c.second} 时间重叠",
    )
    i = i + 1
  }
  buf.to_string()
}
