///|
/// Semester expansion and conflict detection.
///
/// Expansion is deliberately simple date arithmetic: the date of a
/// class in teaching week `w` on weekday `d` is
///   first_monday + (w - 1) * 7 + (d - 1) days
/// where `first_monday` is the Monday of teaching week 1. No time
/// zones are involved because timetables are local wall-clock time;
/// the ICS exporter therefore emits floating local times.

///|
pub fn is_leap_year(year : Int32) -> Bool {
  (year % 4 == 0 && year % 100 != 0) || year % 400 == 0
}

///|
/// Days in a month; 0 for an invalid month number.
pub fn days_in_month(year : Int32, month : Int32) -> Int32 {
  if month == 1 ||
    month == 3 ||
    month == 5 ||
    month == 7 ||
    month == 8 ||
    month == 10 ||
    month == 12 {
    31
  } else if month == 4 || month == 6 || month == 9 || month == 11 {
    30
  } else if month == 2 {
    if is_leap_year(year) {
      29
    } else {
      28
    }
  } else {
    0
  }
}

///|
pub fn is_valid_date(date : Date) -> Bool {
  date.month >= 1 &&
  date.month <= 12 &&
  date.day >= 1 &&
  date.day <= days_in_month(date.year, date.month)
}

///|
/// Add `n` days (may be negative) to a valid date. A semester spans
/// at most ~210 days, so stepping day by day is fast enough and
/// much easier to verify than a serial-day conversion formula.
pub fn date_add_days(date : Date, n : Int32) -> Date {
  let mut year = date.year
  let mut month = date.month
  let mut day = date.day
  let mut remaining = n
  while remaining > 0 {
    day = day + 1
    if day > days_in_month(year, month) {
      day = 1
      month = month + 1
      if month > 12 {
        month = 1
        year = year + 1
      }
    }
    remaining = remaining - 1
  }
  while remaining < 0 {
    day = day - 1
    if day < 1 {
      month = month - 1
      if month < 1 {
        month = 12
        year = year - 1
      }
      day = days_in_month(year, month)
    }
    remaining = remaining + 1
  }
  make_date(year, month, day)
}

///|
/// Zero-pad a number below 100 to two digits ("7" -> "07").
fn pad2(n : Int32) -> String {
  if n < 10 {
    "0\{n}"
  } else {
    "\{n}"
  }
}

///|
/// Format a date as "2026-09-07".
pub fn date_to_string(date : Date) -> String {
  "\{date.year}-\{pad2(date.month)}-\{pad2(date.day)}"
}

///|
/// Format a time as "10:00".
pub fn time_to_string(time : TimeOfDay) -> String {
  "\{pad2(time.hour)}:\{pad2(time.minute)}"
}

///|
/// A common 12-period timetable used by the example program.
/// Real schools differ: pass your own table to `expand_course`.
pub fn default_periods() -> Array[PeriodTime] {
  [
    PeriodTime::{ period: 1, start: make_time(8, 0), finish: make_time(8, 45), },
    PeriodTime::{
      period: 2,
      start: make_time(8, 55),
      finish: make_time(9, 40),
    },
    PeriodTime::{
      period: 3,
      start: make_time(10, 0),
      finish: make_time(10, 45),
    },
    PeriodTime::{
      period: 4,
      start: make_time(10, 55),
      finish: make_time(11, 40),
    },
    PeriodTime::{
      period: 5,
      start: make_time(14, 0),
      finish: make_time(14, 45),
    },
    PeriodTime::{
      period: 6,
      start: make_time(14, 55),
      finish: make_time(15, 40),
    },
    PeriodTime::{
      period: 7,
      start: make_time(16, 0),
      finish: make_time(16, 45),
    },
    PeriodTime::{
      period: 8,
      start: make_time(16, 55),
      finish: make_time(17, 40),
    },
    PeriodTime::{
      period: 9,
      start: make_time(19, 0),
      finish: make_time(19, 45),
    },
    PeriodTime::{
      period: 10,
      start: make_time(19, 55),
      finish: make_time(20, 40),
    },
    PeriodTime::{
      period: 11,
      start: make_time(20, 50),
      finish: make_time(21, 35),
    },
    PeriodTime::{
      period: 12,
      start: make_time(21, 45),
      finish: make_time(22, 30),
    },
  ]
}

///|
fn find_period(periods : Array[PeriodTime], period : Int32) -> PeriodTime? {
  let mut i = 0
  while i < periods.length() {
    if periods[i].period == period {
      return Some(periods[i])
    }
    i = i + 1
  }
  None
}

///|
/// Validate a period table: unique period numbers in 1..20,
/// real clock times, and start strictly before finish.
pub fn validate_periods(
  periods : Array[PeriodTime],
) -> Result[Unit, ParseError] {
  if periods.length() == 0 {
    return Err(parse_error("period table is empty", 0))
  }
  let mut i = 0
  while i < periods.length() {
    let p = periods[i]
    if p.period < 1 || p.period > 20 {
      return Err(parse_error("period number must be 1..20", i))
    }
    let times_ok = p.start.hour >= 0 &&
      p.start.hour <= 23 &&
      p.start.minute >= 0 &&
      p.start.minute <= 59 &&
      p.finish.hour >= 0 &&
      p.finish.hour <= 23 &&
      p.finish.minute >= 0 &&
      p.finish.minute <= 59
    if !times_ok {
      return Err(parse_error("invalid period clock time", i))
    }
    if p.start.hour * 60 + p.start.minute >=
      p.finish.hour * 60 + p.finish.minute {
      return Err(parse_error("period start must be before finish", i))
    }
    let mut j = i + 1
    while j < periods.length() {
      if periods[j].period == p.period {
        return Err(parse_error("duplicate period in period table", j))
      }
      j = j + 1
    }
    i = i + 1
  }
  Ok(())
}

///|
/// Validate one course record (for courses built by hand via
/// `make_course`, bypassing the text parser): non-empty name,
/// weekday 1..7, period range in order within 1..20, and weeks
/// within 1..30 with no duplicates.
pub fn validate_course(course : Course) -> Result[Unit, ParseError] {
  if course.name.length() == 0 {
    return Err(parse_error("course name is empty", 0))
  }
  if course.weekday < 1 || course.weekday > 7 {
    return Err(parse_error("weekday must be 1..7", 0))
  }
  if course.first_period < 1 ||
    course.last_period > 20 ||
    course.first_period > course.last_period {
    return Err(parse_error("period range must be within 1..20 and in order", 0))
  }
  if course.weeks.length() == 0 {
    return Err(parse_error("course has no teaching weeks", 0))
  }
  let mut i = 0
  while i < course.weeks.length() {
    let week = course.weeks[i]
    if week < 1 || week > 30 {
      return Err(parse_error("teaching week must be 1..30", i))
    }
    let mut j = i + 1
    while j < course.weeks.length() {
      if course.weeks[j] == week {
        return Err(parse_error("duplicate teaching week", j))
      }
      j = j + 1
    }
    i = i + 1
  }
  Ok(())
}

///|
/// Expand one recurring course into concrete events.
/// `first_monday` is the Monday of teaching week 1.
pub fn expand_course(
  course : Course,
  first_monday : Date,
  periods : Array[PeriodTime],
) -> Result[Array[Event], ParseError] {
  if !is_valid_date(first_monday) {
    return Err(parse_error("invalid semester start date", 0))
  }
  if weekday_absolute(first_monday) != 1 {
    return Err(
      parse_error(
        "first_monday \{date_to_string(first_monday)} is not a Monday",
        0,
      ),
    )
  }
  match validate_course(course) {
    Err(e) => return Err(e)
    Ok(_) => ()
  }
  match validate_periods(periods) {
    Err(e) => return Err(e)
    Ok(_) => ()
  }
  let mut start = make_time(0, 0)
  let mut finish = make_time(0, 0)
  let mut failure : ParseError? = None
  match find_period(periods, course.first_period) {
    Some(p) => start = p.start
    None =>
      failure = Some(
        parse_error("period \{course.first_period} not in period table", 0),
      )
  }
  match failure {
    Some(_) => ()
    None =>
      match find_period(periods, course.last_period) {
        Some(p) => finish = p.finish
        None =>
          failure = Some(
            parse_error("period \{course.last_period} not in period table", 0),
          )
      }
  }
  match failure {
    Some(e) => Err(e)
    None => {
      let events : Array[Event] = []
      let mut i = 0
      while i < course.weeks.length() {
        let week = course.weeks[i]
        let offset = (week - 1) * 7 + (course.weekday - 1)
        events.push(Event::{
          course_name: course.name,
          teacher: course.teacher,
          location: course.location,
          week,
          weekday: course.weekday,
          date: date_add_days(first_monday, offset),
          start,
          finish,
        })
        i = i + 1
      }
      Ok(events)
    }
  }
}

///|
/// Ordering key comparison for events: earlier date first, then
/// earlier start time. Returns true if `a` should come before `b`.
fn event_before(a : Event, b : Event) -> Bool {
  let a_day = a.date.year * 372 + a.date.month * 31 + a.date.day
  let b_day = b.date.year * 372 + b.date.month * 31 + b.date.day
  if a_day != b_day {
    a_day < b_day
  } else {
    a.start.hour * 60 + a.start.minute < b.start.hour * 60 + b.start.minute
  }
}

///|
/// In-place insertion sort by date then start time: a semester
/// has at most a few hundred events.
fn sort_events(all : Array[Event]) -> Unit {
  let mut a = 1
  while a < all.length() {
    let key = all[a]
    let mut b = a - 1
    while b >= 0 && event_before(key, all[b]) {
      all[b + 1] = all[b]
      b = b - 1
    }
    all[b + 1] = key
    a = a + 1
  }
}

///|
/// Expand several courses and return all events sorted by date
/// and start time. Fails on the first invalid course.
pub fn expand_courses(
  courses : Array[Course],
  first_monday : Date,
  periods : Array[PeriodTime],
) -> Result[Array[Event], ParseError] {
  let all : Array[Event] = []
  let mut failure : ParseError? = None
  let mut i = 0
  while i < courses.length() {
    match failure {
      Some(_) => ()
      None =>
        match expand_course(courses[i], first_monday, periods) {
          Ok(events) => {
            let mut j = 0
            while j < events.length() {
              all.push(events[j])
              j = j + 1
            }
          }
          Err(e) => failure = Some(e)
        }
    }
    i = i + 1
  }
  match failure {
    Some(e) => Err(e)
    None => {
      sort_events(all)
      Ok(all)
    }
  }
}

///|
/// Find every pair of courses that collide: same weekday,
/// overlapping period ranges, and at least one shared week.
/// A 单周 course and a 双周 course at the same time do NOT collide,
/// which is exactly the case students get wrong by eye.
pub fn find_conflicts(courses : Array[Course]) -> Array[Conflict] {
  let conflicts : Array[Conflict] = []
  let mut i = 0
  while i < courses.length() {
    let mut j = i + 1
    while j < courses.length() {
      let a = courses[i]
      let b = courses[j]
      let same_day = a.weekday == b.weekday
      let periods_overlap = a.first_period <= b.last_period &&
        b.first_period <= a.last_period
      if same_day && periods_overlap {
        let shared : Array[Int32] = []
        let mut k = 0
        while k < a.weeks.length() {
          if contains_int(b.weeks, a.weeks[k]) &&
            !contains_int(shared, a.weeks[k]) {
            shared.push(a.weeks[k])
          }
          k = k + 1
        }
        if shared.length() > 0 {
          sort_ints(shared)
          conflicts.push(Conflict::{
            first: a.name,
            second: b.name,
            weekday: a.weekday,
            weeks: shared,
          })
        }
      }
      j = j + 1
    }
    i = i + 1
  }
  conflicts
}

///|
/// One-line human-readable summary of an event, used by the
/// example program: "2026-09-08 周二 10:00-10:45 高等数学 @教3-201 （第1周）"
pub fn event_to_string(event : Event) -> String {
  let weekday_name = match event.weekday {
    1 => "周一"
    2 => "周二"
    3 => "周三"
    4 => "周四"
    5 => "周五"
    6 => "周六"
    7 => "周日"
    _ => "周?"
  }
  "\{date_to_string(event.date)} \{weekday_name} \{time_to_string(event.start)}-\{time_to_string(event.finish)} \{event.course_name} @\{event.location} （第\{event.week}周）"
}
