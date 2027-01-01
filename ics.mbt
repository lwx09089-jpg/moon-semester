///|
/// iCalendar (.ics, RFC 5545 subset) export.
///
/// Deliberate subset, chosen so the output imports cleanly into
/// Apple/Google/Outlook calendars and phone calendar apps:
/// - One VEVENT per concrete class session (no RRULE): expansion
///   already happened in `expand_courses`, so single/double-week
///   courses need no recurrence exceptions.
/// - Floating local time (DTSTART:20260908T100000, no time zone):
///   a timetable means "10:00 wherever the campus is".
/// - Text escaping for backslash, semicolon, comma and newlines.
/// - CRLF line endings and folding of long lines at 75 octets,
///   as RFC 5545 requires. Folding counts UTF-8 octets, not
///   characters, so Chinese course names fold correctly.
/// - Deterministic UIDs derived from the event content, so
///   re-exporting the same timetable does not duplicate events
///   in calendar apps that de-duplicate by UID.

///|
/// Escape a text value for use in SUMMARY / LOCATION / DESCRIPTION.
pub fn escape_ics_text(text : String) -> String {
  let buf = StringBuilder()
  let len = text.length()
  let mut i = 0
  while i < len {
    let c = text.get_char(i).unwrap_or('\u{0}')
    if c == '\\' {
      buf.write_string("\\\\")
    } else if c == ';' {
      buf.write_string("\\;")
    } else if c == ',' {
      buf.write_string("\\,")
    } else if c == '\n' {
      buf.write_string("\\n")
    } else if c == '\r' {
      // Drop CR; a following LF becomes \n above.
      ()
    } else {
      buf.write_char(c)
    }
    i = i + 1
  }
  buf.to_string()
}

///|
/// UTF-8 octet length of one character, approximated from its code
/// point. Surrogate halves of astral characters count as 3 each,
/// which only makes folding slightly conservative.
fn utf8_octets(c : Char) -> Int32 {
  let code = c.to_int()
  if code < 0x80 {
    1
  } else if code < 0x800 {
    2
  } else if code < 0x10000 {
    3
  } else {
    4
  }
}

///|
/// Fold one logical line to at most 75 octets per physical line,
/// continuing with CRLF + one space (RFC 5545 section 3.1).
/// The returned string has no trailing CRLF.
pub fn fold_ics_line(line : String) -> String {
  let buf = StringBuilder()
  let len = line.length()
  let mut column_octets = 0
  let mut i = 0
  while i < len {
    let c = line.get_char(i).unwrap_or('\u{0}')
    let size = utf8_octets(c)
    if column_octets + size > 75 {
      buf.write_string("\r\n ")
      column_octets = 1
    }
    buf.write_char(c)
    column_octets = column_octets + size
    i = i + 1
  }
  buf.to_string()
}

///|
/// "20260908T100000" floating local date-time.
fn ics_datetime(date : Date, time : TimeOfDay) -> String {
  "\{date.year}\{pad2(date.month)}\{pad2(date.day)}T\{pad2(time.hour)}\{pad2(time.minute)}00"
}

///|
/// Small deterministic hash (djb2 variant, kept positive) so UIDs
/// are stable across runs and machines.
fn stable_hash(text : String) -> Int32 {
  let mut hash = 5381
  let len = text.length()
  let mut i = 0
  while i < len {
    let code = text.get_char(i).unwrap_or('\u{0}').to_int()
    // Reduce before multiplying: Int is 32-bit on wasm, so
    // hash * 33 would overflow (and go negative) without this.
    hash = (hash % 10000000 * 33 + code) % 1000000007
    i = i + 1
  }
  hash
}

///|
fn event_uid(event : Event, index : Int32) -> String {
  let seed = "\{event.course_name}|\{date_to_string(event.date)}|\{time_to_string(event.start)}|\{event.location}"
  "\{stable_hash(seed)}-\{index}@moon-semester"
}

///|
/// Render events as a complete .ics calendar.
/// `dtstamp` is the creation timestamp in UTC form, supplied by the
/// caller (e.g. "20260901T000000Z") because this pure library does
/// not read the system clock; that keeps output reproducible and
/// testable on every target (wasm / js / native).
pub fn to_ics(
  events : Array[Event],
  calendar_name : String,
  dtstamp : String,
) -> String {
  to_ics_tz(events, calendar_name, dtstamp, "")
}

///|
/// Like `to_ics`, but pin events to a named time zone.
/// `tzid` "Asia/Shanghai" emits a VTIMEZONE block (fixed UTC+8,
/// no DST since 1991) and `DTSTART;TZID=Asia/Shanghai:...`, so
/// the calendar stays correct when the student travels. An empty
/// `tzid` means floating local time, exactly like `to_ics`.
/// Other zone names are passed through as TZID without a
/// VTIMEZONE block (most calendar apps resolve IANA names).
pub fn to_ics_tz(
  events : Array[Event],
  calendar_name : String,
  dtstamp : String,
  tzid : String,
) -> String {
  let buf = StringBuilder()
  let lines : Array[String] = [
    "BEGIN:VCALENDAR",
    "VERSION:2.0",
    "PRODID:-//moon-semester//Timetable//CN",
    "CALSCALE:GREGORIAN",
    "METHOD:PUBLISH",
    "X-WR-CALNAME:\{escape_ics_text(calendar_name)}",
  ]
  if tzid == "Asia/Shanghai" {
    lines.push("BEGIN:VTIMEZONE")
    lines.push("TZID:Asia/Shanghai")
    lines.push("BEGIN:STANDARD")
    lines.push("DTSTART:19700101T000000")
    lines.push("TZOFFSETFROM:+0800")
    lines.push("TZOFFSETTO:+0800")
    lines.push("TZNAME:CST")
    lines.push("END:STANDARD")
    lines.push("END:VTIMEZONE")
  }
  let tz_param = if tzid.length() > 0 { ";TZID=\{tzid}" } else { "" }
  let mut i = 0
  while i < events.length() {
    let event = events[i]
    lines.push("BEGIN:VEVENT")
    lines.push("UID:\{event_uid(event, i)}")
    lines.push("DTSTAMP:\{dtstamp}")
    lines.push("DTSTART\{tz_param}:\{ics_datetime(event.date, event.start)}")
    lines.push("DTEND\{tz_param}:\{ics_datetime(event.date, event.finish)}")
    lines.push("SUMMARY:\{escape_ics_text(event.course_name)}")
    if event.location.length() > 0 {
      lines.push("LOCATION:\{escape_ics_text(event.location)}")
    }
    if event.teacher.length() > 0 {
      let description = "教师：\{event.teacher}（第\{event.week}周）"
      lines.push("DESCRIPTION:\{escape_ics_text(description)}")
    }
    lines.push("END:VEVENT")
    i = i + 1
  }
  lines.push("END:VCALENDAR")
  let mut j = 0
  while j < lines.length() {
    buf.write_string(fold_ics_line(lines[j]))
    buf.write_string("\r\n")
    j = j + 1
  }
  buf.to_string()
}
