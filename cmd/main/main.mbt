///|
/// Runnable example: parse a small fictional timetable, expand it
/// for a semester starting Monday 2026-09-07, report conflicts,
/// and print the generated .ics calendar.
///
/// Run from the project root: `moon run cmd/main`
fn main {
  let lines = [
    "高等数学|张老师|教3-201|周二|3-4|1-16周（单周）", "大学物理|王老师|教2-105|周二|3-4|2-16周（双周）",
    "程序设计|刘老师|机房A|周四|5-6|1-16周", "体育|陈老师|操场|周五|7-8|1-8周",
    // Deliberate collision with 程序设计 in weeks 5-8, to demo
    // conflict detection.
     "实验课|刘老师|实验室|周四|6-7|5-8周",
  ]
  let courses : Array[@lib.Course] = []
  let mut i = 0
  while i < lines.length() {
    match @lib.parse_course_line(lines[i]) {
      Ok(course) => courses.push(course)
      Err(e) => {
        let line_no = i + 1
        let message = e.message
        println("解析失败（第 \{line_no} 行）: \{message}")
      }
    }
    i = i + 1
  }
  let first_monday = @lib.make_date(2026, 9, 7)
  match @lib.expand_courses(courses, first_monday, @lib.default_periods()) {
    Ok(events) => {
      let total = events.length()
      println("共展开 \{total} 次课，前 6 次：")
      let mut j = 0
      while j < events.length() && j < 6 {
        let summary = @lib.event_to_string(events[j])
        println("  \{summary}")
        j = j + 1
      }
      let conflicts = @lib.find_conflicts(courses)
      let conflict_count = conflicts.length()
      println("冲突检测：\{conflict_count} 处")
      let mut k = 0
      while k < conflicts.length() {
        let c = conflicts[k]
        let first = c.first
        let second = c.second
        let weekday = c.weekday
        println("  \{first} 与 \{second} 在星期\{weekday} 冲突")
        let mut w = 0
        while w < c.weeks.length() {
          let week = c.weeks[w]
          println("    第 \{week} 周")
          w = w + 1
        }
        k = k + 1
      }
      println("---- timetable.ics ----")
      let ics = @lib.to_ics(events, "2026秋课表", "20260901T000000Z")
      println(ics)
    }
    Err(e) => {
      let message = e.message
      println("展开失败: \{message}")
    }
  }
}
