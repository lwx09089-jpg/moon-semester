///|
/// Core data types for moon-semester.
///
/// Design notes:
/// - Weekday is 1..7 where 1 = Monday and 7 = Sunday, matching how
///   Chinese university timetables write 周一..周日.
/// - A `Course` is the *recurring* description (weekday + period range
///   + list of teaching weeks). An `Event` is one concrete occurrence
///   after expansion against a semester start date.
/// - All public structs are `pub(all)` so library users (and the
///   black-box tests) can construct and read them directly.
/// - Errors are returned as `Result[T, ParseError]` values instead of
///   being raised, so callers can show the message + position.

///|
/// A calendar date. Validity is checked by `is_valid_date`.
#derive(Eq, Debug)
pub(all) struct Date {
  year : Int32
  month : Int32
  day : Int32
}

///|
/// A wall-clock time of day (no time zone; timetables are local).
#derive(Eq, Debug)
pub(all) struct TimeOfDay {
  hour : Int32
  minute : Int32
}

///|
/// One teaching period (节次) and its clock time.
#derive(Eq, Debug)
pub(all) struct PeriodTime {
  period : Int32
  start : TimeOfDay
  finish : TimeOfDay
}

///|
/// A recurring course as written in a 教务系统 timetable.
#derive(Eq, Debug)
pub(all) struct Course {
  name : String
  teacher : String
  location : String
  weekday : Int32
  first_period : Int32
  last_period : Int32
  weeks : Array[Int32]
}

///|
/// One concrete class session after semester expansion.
#derive(Eq, Debug)
pub(all) struct Event {
  course_name : String
  teacher : String
  location : String
  week : Int32
  weekday : Int32
  date : Date
  start : TimeOfDay
  finish : TimeOfDay
}

///|
/// Two courses that collide: same weekday, overlapping periods,
/// and at least one shared teaching week.
#derive(Eq, Debug)
pub(all) struct Conflict {
  first : String
  second : String
  weekday : Int32
  weeks : Array[Int32]
}

///|
/// A parse/validation error with message and character position.
#derive(Eq, Debug)
pub(all) struct ParseError {
  message : String
  position : Int32
}

///|
/// Convenience constructor for `Date`.
pub fn make_date(year : Int32, month : Int32, day : Int32) -> Date {
  Date::{ year, month, day, }
}

///|
/// Convenience constructor for `TimeOfDay`.
pub fn make_time(hour : Int32, minute : Int32) -> TimeOfDay {
  TimeOfDay::{ hour, minute, }
}

///|
/// Convenience constructor for `Course`.
pub fn make_course(
  name : String,
  teacher : String,
  location : String,
  weekday : Int32,
  first_period : Int32,
  last_period : Int32,
  weeks : Array[Int32],
) -> Course {
  Course::{
    name,
    teacher,
    location,
    weekday,
    first_period,
    last_period,
    weeks,
  }
}

///|
/// Internal helper: build a `ParseError`.
fn parse_error(message : String, position : Int32) -> ParseError {
  ParseError::{ message, position, }
}
