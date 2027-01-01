///|
/// Parsing of Chinese university timetable text:
/// week expressions (周次), weekdays (星期) and period ranges (节次).
///
/// Accepted week-expression examples:
///   "1-16"          every week from 1 to 16
///   "1-16周（单周）"   odd weeks only (单周)
///   "2-16双周"       even weeks only (双周)
///   "1,3,5-8"       explicit list mixed with a range
///   "第1－16周"      full-width punctuation and 第/周 decorations
///   "1~16" / "1—16"  other range separators seen in 教务 exports
///
/// Strategy: first normalize the input into an array of character
/// codes (full-width digits/punctuation become ASCII, decorations
/// such as 第/周/parentheses are dropped, 单/双 is recorded as a
/// parity filter), then run a small hand-written parser over the
/// codes. Working on codes avoids depending on regex (MoonBit core
/// has none) and keeps error positions meaningful.
///
/// Note on strings: MoonBit `String` is a sequence of UTF-16 code
/// units and `get_char(i)` indexes by code unit. All characters in
/// timetable text are in the BMP (one code unit each), so indexing
/// is exact here; astral characters (emoji) would need care.

///|
/// Largest teaching-week number accepted. A semester is far shorter
/// than 30 weeks; the bound catches typos such as "1-160".
pub const MAX_WEEK : Int32 = 30

///|
/// Largest period （节次） number accepted.
pub const MAX_PERIOD : Int32 = 20

///|
/// Normalize a week expression into ASCII-ish character codes plus
/// a parity filter: 0 = all weeks, 1 = odd only （单周）, 2 = even
/// only （双周）. If both 单 and 双 appear, the last one wins.
fn normalize_week_codes(input : String) -> (Array[Int32], Int32) {
  let codes : Array[Int32] = []
  let mut parity = 0
  let len = input.length()
  let mut i = 0
  while i < len {
    let c = input.get_char(i).unwrap_or('\u{0}')
    let code = c.to_int()
    if c == '单' {
      parity = 1
    } else if c == '双' {
      parity = 2
    } else if code >= 0xFF10 && code <= 0xFF19 {
      // Full-width digit ０-９ -> 0-9
      codes.push(code - 0xFF10 + 48)
    } else if code == 0xFF0D ||
      code == 0x2014 ||
      code == 0x2013 ||
      code == 0xFF5E ||
      c == '~' ||
      c == '至' {
      codes.push(45) // '-'
    } else if code == 0xFF0C || code == 0x3001 || code == 0xFF1B || c == ';' {
      codes.push(44) // ','
    } else if c == ' ' ||
      c == '\t' ||
      code == 0x3000 ||
      c == '第' ||
      c == '周' ||
      c == '(' ||
      c == ')' ||
      code == 0xFF08 ||
      code == 0xFF09 {
      // Decorations and whitespace are dropped.
      ()
    } else {
      codes.push(code)
    }
    i = i + 1
  }
  (codes, parity)
}

///|
/// Parse a decimal number starting at `start` in `codes`.
/// Returns (value, next_index); next_index == start means no digits.
fn parse_number(codes : Array[Int32], start : Int32) -> (Int32, Int32) {
  let mut value = 0
  let mut i = start
  while i < codes.length() && codes[i] >= 48 && codes[i] <= 57 {
    if value < 10000 {
      value = value * 10 + (codes[i] - 48)
    }
    i = i + 1
  }
  (value, i)
}

///|
fn contains_int(xs : Array[Int32], x : Int32) -> Bool {
  let mut i = 0
  while i < xs.length() {
    if xs[i] == x {
      return true
    }
    i = i + 1
  }
  false
}

///|
/// In-place insertion sort. Week lists are tiny (<= 30 entries),
/// so the simple algorithm is the right trade-off; it also avoids
/// depending on a `Compare` instance. NOTE: MoonBit arrays have
/// reference semantics, so this mutates the caller's array.
fn sort_ints(xs : Array[Int32]) -> Unit {
  let mut i = 1
  while i < xs.length() {
    let key = xs[i]
    let mut j = i - 1
    while j >= 0 && xs[j] > key {
      xs[j + 1] = xs[j]
      j = j - 1
    }
    xs[j + 1] = key
    i = i + 1
  }
}

///|
/// Parse a week expression into a sorted, de-duplicated list of
/// teaching weeks. See the file header for accepted forms.
pub fn parse_weeks(input : String) -> Result[Array[Int32], ParseError] {
  let (codes, parity) = normalize_week_codes(input)
  if codes.length() == 0 {
    return Err(parse_error("empty week expression", 0))
  }
  let result : Array[Int32] = []
  let mut i = 0
  while i < codes.length() {
    let item_start = i
    let (lo, after_lo) = parse_number(codes, i)
    if after_lo == i {
      return Err(parse_error("expected a week number", i))
    }
    i = after_lo
    let mut hi = lo
    if i < codes.length() && codes[i] == 45 {
      i = i + 1
      let (parsed_hi, after_hi) = parse_number(codes, i)
      if after_hi == i {
        return Err(parse_error("expected a week number after '-'", i))
      }
      hi = parsed_hi
      i = after_hi
    }
    if lo < 1 || hi > MAX_WEEK || lo > hi {
      return Err(
        parse_error(
          "invalid week range \{lo}-\{hi} (weeks must be 1..\{MAX_WEEK})",
          item_start,
        ),
      )
    }
    let mut w = lo
    while w <= hi {
      let parity_ok = parity == 0 ||
        (parity == 1 && w % 2 == 1) ||
        (parity == 2 && w % 2 == 0)
      if parity_ok && !contains_int(result, w) {
        result.push(w)
      }
      w = w + 1
    }
    if i < codes.length() {
      if codes[i] == 44 {
        i = i + 1
        if i >= codes.length() {
          return Err(parse_error("trailing ',' in week expression", i))
        }
      } else {
        return Err(parse_error("unexpected character in week expression", i))
      }
    }
  }
  if result.length() == 0 {
    return Err(
      parse_error("no teaching weeks left after 单/双周 filtering", 0),
    )
  }
  sort_ints(result)
  Ok(result)
}

///|
/// Parse a weekday: "周一".."周日"/"周天", "星期二", or a digit "1".."7".
/// Returns 1 (Monday) .. 7 (Sunday).
pub fn parse_weekday(input : String) -> Result[Int32, ParseError] {
  let len = input.length()
  let mut i = 0
  while i < len {
    let c = input.get_char(i).unwrap_or('\u{0}')
    let code = c.to_int()
    if c == '一' {
      return Ok(1)
    } else if c == '二' {
      return Ok(2)
    } else if c == '三' {
      return Ok(3)
    } else if c == '四' {
      return Ok(4)
    } else if c == '五' {
      return Ok(5)
    } else if c == '六' {
      return Ok(6)
    } else if c == '日' || c == '天' {
      return Ok(7)
    } else if code >= 48 && code <= 57 {
      // A bare digit is fine ("2"), a multi-digit number is not
      // a weekday ("12" must not silently become Monday).
      if i + 1 < len {
        let next = input.get_char(i + 1).unwrap_or('\u{0}').to_int()
        if next >= 48 && next <= 57 {
          return Err(parse_error("unrecognized weekday: \{input}", i))
        }
      }
      if code >= 49 && code <= 55 {
        return Ok(code - 48)
      }
      return Err(parse_error("weekday digit must be 1..7: \{input}", i))
    } else if code >= 0xFF11 && code <= 0xFF17 {
      return Ok(code - 0xFF10)
    }
    i = i + 1
  }
  Err(parse_error("unrecognized weekday: \{input}", 0))
}

///|
/// Extract every decimal number in a string (full-width digits ok).
fn extract_numbers(input : String) -> Array[Int32] {
  let numbers : Array[Int32] = []
  let len = input.length()
  let mut i = 0
  while i < len {
    let c = input.get_char(i).unwrap_or('\u{0}')
    let code = c.to_int()
    let digit = if code >= 48 && code <= 57 {
      code - 48
    } else if code >= 0xFF10 && code <= 0xFF19 {
      code - 0xFF10
    } else {
      -1
    }
    if digit >= 0 {
      let mut value = digit
      i = i + 1
      let mut scanning = true
      while scanning && i < len {
        let c2 = input.get_char(i).unwrap_or('\u{0}')
        let code2 = c2.to_int()
        let digit2 = if code2 >= 48 && code2 <= 57 {
          code2 - 48
        } else if code2 >= 0xFF10 && code2 <= 0xFF19 {
          code2 - 0xFF10
        } else {
          -1
        }
        if digit2 >= 0 {
          if value < 10000 {
            value = value * 10 + digit2
          }
          i = i + 1
        } else {
          scanning = false
        }
      }
      numbers.push(value)
    } else {
      i = i + 1
    }
  }
  numbers
}

///|
/// Parse a period range: "3-4", "第3-4节", "3,4" or a single "5".
/// Returns (first_period, last_period).
pub fn parse_period_range(input : String) -> Result[(Int32, Int32), ParseError] {
  let numbers = extract_numbers(input)
  if numbers.length() == 0 || numbers.length() > 2 {
    return Err(parse_error("expected a period range like 3-4: \{input}", 0))
  }
  let lo = numbers[0]
  let hi = if numbers.length() == 2 { numbers[1] } else { lo }
  if lo < 1 || hi > MAX_PERIOD || lo > hi {
    return Err(
      parse_error(
        "invalid period range \{lo}-\{hi} (periods must be 1..\{MAX_PERIOD})",
        0,
      ),
    )
  }
  Ok((lo, hi))
}

///|
/// Trim ASCII and full-width spaces from both ends.
fn trim_field(input : String) -> String {
  let len = input.length()
  let mut start = 0
  let mut stop = len
  let mut trimming = true
  while trimming && start < stop {
    let c = input.get_char(start).unwrap_or('\u{0}')
    if c == ' ' || c == '\t' || c.to_int() == 0x3000 {
      start = start + 1
    } else {
      trimming = false
    }
  }
  trimming = true
  while trimming && stop > start {
    let c = input.get_char(stop - 1).unwrap_or('\u{0}')
    if c == ' ' || c == '\t' || c.to_int() == 0x3000 {
      stop = stop - 1
    } else {
      trimming = false
    }
  }
  let buf = StringBuilder()
  let mut i = start
  while i < stop {
    buf.write_char(input.get_char(i).unwrap_or('\u{0}'))
    i = i + 1
  }
  buf.to_string()
}

///|
/// Split a course line on '|' or the full-width '｜'.
fn split_fields(input : String) -> Array[String] {
  let fields : Array[String] = []
  let len = input.length()
  let mut buf = StringBuilder()
  let mut i = 0
  while i < len {
    let c = input.get_char(i).unwrap_or('\u{0}')
    if c == '|' || c.to_int() == 0xFF5C {
      fields.push(trim_field(buf.to_string()))
      buf = StringBuilder()
    } else {
      buf.write_char(c)
    }
    i = i + 1
  }
  fields.push(trim_field(buf.to_string()))
  fields
}

///|
/// Parse one course line in the documented paste-friendly format:
///
///   课程名|教师|地点|周二|3-4|1-16周（单周）
///
/// Teacher and location may be empty. This is the input format a
/// student can produce by copying from a 教务系统 page and adding
/// separators; scraping each school's HTML is out of scope.
pub fn parse_course_line(input : String) -> Result[Course, ParseError] {
  let fields = split_fields(input)
  if fields.length() != 6 {
    return Err(
      parse_error(
        "expected 6 fields 课程名|教师|地点|星期|节次|周次, got \{fields.length()}",
        0,
      ),
    )
  }
  if fields[0].length() == 0 {
    return Err(parse_error("course name is empty", 0))
  }
  let mut weekday = 0
  let mut first_period = 0
  let mut last_period = 0
  let weeks : Array[Int32] = []
  let mut failure : ParseError? = None
  match parse_weekday(fields[3]) {
    Ok(v) => weekday = v
    Err(e) => failure = Some(e)
  }
  match failure {
    Some(_) => ()
    None =>
      match parse_period_range(fields[4]) {
        Ok((lo, hi)) => {
          first_period = lo
          last_period = hi
        }
        Err(e) => failure = Some(e)
      }
  }
  match failure {
    Some(_) => ()
    None =>
      match parse_weeks(fields[5]) {
        Ok(ws) => {
          let mut i = 0
          while i < ws.length() {
            weeks.push(ws[i])
            i = i + 1
          }
        }
        Err(e) => failure = Some(e)
      }
  }
  match failure {
    Some(e) => Err(e)
    None =>
      Ok(
        make_course(
          fields[0],
          fields[1],
          fields[2],
          weekday,
          first_period,
          last_period,
          weeks,
        ),
      )
  }
}

///|
/// Parse a whole pasted timetable: one course per line, blank
/// lines and lines starting with '#' are skipped. On failure the
/// error position is the 1-based line number, so the student can
/// find the offending line in what they pasted.
pub fn parse_course_lines(input : String) -> Result[Array[Course], ParseError] {
  let courses : Array[Course] = []
  let len = input.length()
  let mut line_no = 1
  let mut buf = StringBuilder()
  let mut i = 0
  let mut failure : ParseError? = None
  while i <= len {
    let at_end = i == len
    let c = if at_end { '\n' } else { input.get_char(i).unwrap_or('\u{0}') }
    if c == '\n' {
      let line = trim_field(buf.to_string())
      buf = StringBuilder()
      match failure {
        Some(_) => ()
        None =>
          if line.length() > 0 && !line.has_prefix("#") {
            match parse_course_line(line) {
              Ok(course) => courses.push(course)
              Err(e) =>
                failure = Some(
                  parse_error("line \{line_no}: \{e.message}", line_no),
                )
            }
          }
      }
      line_no = line_no + 1
    } else if c != '\r' {
      buf.write_char(c)
    }
    i = i + 1
  }
  match failure {
    Some(e) => Err(e)
    None => Ok(courses)
  }
}
