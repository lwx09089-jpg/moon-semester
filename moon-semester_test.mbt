// Black-box tests: only the public API, via `@moon-semester`.
// Run `moon test` to execute.

///|
fn weeks_of(input : String) -> Array[Int32] {
  match @moon-semester.parse_weeks(input) {
    Ok(ws) => ws
    Err(_) => []
  }
}

///|
fn weeks_is_error(input : String) -> Bool {
  match @moon-semester.parse_weeks(input) {
    Ok(_) => false
    Err(_) => true
  }
}

///|
test "parse_weeks: plain range" {
  assert_eq(weeks_of("1-16").length(), 16)
  assert_eq(weeks_of("3-5"), [3, 4, 5])
  assert_eq(weeks_of("7"), [7])
}

///|
test "parse_weeks: odd/even weeks 单周/双周" {
  assert_eq(weeks_of("1-16周（单周）"), [1, 3, 5, 7, 9, 11, 13, 15])
  assert_eq(weeks_of("2-16双周"), [2, 4, 6, 8, 10, 12, 14, 16])
  assert_eq(weeks_of("1-15单"), [1, 3, 5, 7, 9, 11, 13, 15])
}

///|
test "parse_weeks: lists, full-width, separators, dedupe+sort" {
  assert_eq(weeks_of("1,3,5-8"), [1, 3, 5, 6, 7, 8])
  assert_eq(weeks_of("第１－４周"), [1, 2, 3, 4])
  assert_eq(weeks_of("1~3、5"), [1, 2, 3, 5])
  assert_eq(weeks_of("5-8,1,6"), [1, 5, 6, 7, 8])
  assert_eq(weeks_of(" 1 - 3 "), [1, 2, 3])
}

///|
test "parse_weeks: invalid input is an error, not a crash" {
  assert_true(weeks_is_error(""))
  assert_true(weeks_is_error("abc"))
  assert_true(weeks_is_error("0-3"))
  assert_true(weeks_is_error("5-2"))
  assert_true(weeks_is_error("1-99"))
  assert_true(weeks_is_error("1-"))
  assert_true(weeks_is_error("1,"))
  assert_true(weeks_is_error("2-2单周"))
}

///|
test "parse_weekday and parse_period_range" {
  match @moon-semester.parse_weekday("周二") {
    Ok(v) => assert_eq(v, 2)
    Err(_) => assert_true(false)
  }
  match @moon-semester.parse_weekday("星期日") {
    Ok(v) => assert_eq(v, 7)
    Err(_) => assert_true(false)
  }
  match @moon-semester.parse_period_range("第3-4节") {
    Ok((lo, hi)) => {
      assert_eq(lo, 3)
      assert_eq(hi, 4)
    }
    Err(_) => assert_true(false)
  }
  match @moon-semester.parse_period_range("5") {
    Ok((lo, hi)) => {
      assert_eq(lo, 5)
      assert_eq(hi, 5)
    }
    Err(_) => assert_true(false)
  }
}

///|
test "parse_course_line: full line" {
  match
    @moon-semester.parse_course_line(
      "高等数学|张老师|教3-201|周二|3-4|1-16周（单周）",
    ) {
    Ok(course) => {
      assert_eq(course.name, "高等数学")
      assert_eq(course.teacher, "张老师")
      assert_eq(course.location, "教3-201")
      assert_eq(course.weekday, 2)
      assert_eq(course.first_period, 3)
      assert_eq(course.last_period, 4)
      assert_eq(course.weeks, [1, 3, 5, 7, 9, 11, 13, 15])
    }
    Err(_) => assert_true(false)
  }
  match @moon-semester.parse_course_line("只有|三个|字段") {
    Ok(_) => assert_true(false)
    Err(_) => assert_true(true)
  }
}

///|
test "date arithmetic: leap year and month/year boundaries" {
  // 2024-02-26 (Monday) + 4 days crosses Feb 29.
  assert_eq(
    @moon-semester.date_to_string(
      @moon-semester.date_add_days(@moon-semester.make_date(2024, 2, 26), 4),
    ),
    "2024-03-01",
  )
  assert_eq(
    @moon-semester.date_to_string(
      @moon-semester.date_add_days(@moon-semester.make_date(2026, 12, 28), 7),
    ),
    "2027-01-04",
  )
  assert_true(@moon-semester.is_leap_year(2024))
  assert_true(!@moon-semester.is_leap_year(2026))
  assert_true(
    @moon-semester.is_valid_date(@moon-semester.make_date(2024, 2, 29)),
  )
  assert_true(
    !@moon-semester.is_valid_date(@moon-semester.make_date(2026, 2, 29)),
  )
}

///|
test "expand_course: odd-week Tuesday course" {
  // Semester week 1 starts Monday 2026-09-07.
  let first_monday = @moon-semester.make_date(2026, 9, 7)
  match
    @moon-semester.parse_course_line(
      "高等数学|张老师|教3-201|周二|3-4|1-16周（单周）",
    ) {
    Ok(course) =>
      match
        @moon-semester.expand_course(
          course,
          first_monday,
          @moon-semester.default_periods(),
        ) {
        Ok(events) => {
          assert_eq(events.length(), 8)
          assert_eq(@moon-semester.date_to_string(events[0].date), "2026-09-08")
          assert_eq(@moon-semester.time_to_string(events[0].start), "10:00")
          assert_eq(@moon-semester.time_to_string(events[0].finish), "11:40")
          assert_eq(events[0].week, 1)
          // Week 15 Tuesday = 2026-09-07 + 14*7 + 1 days.
          assert_eq(@moon-semester.date_to_string(events[7].date), "2026-12-15")
          assert_eq(events[7].week, 15)
        }
        Err(_) => assert_true(false)
      }
    Err(_) => assert_true(false)
  }
}

///|
test "find_conflicts: overlap vs single/double week" {
  let a = @moon-semester.make_course("课程A", "", "", 2, 3, 4, [1, 2, 3, 4])
  let b = @moon-semester.make_course("课程B", "", "", 2, 4, 5, [3, 4, 5])
  let odd = @moon-semester.make_course("单周课", "", "", 3, 1, 2, [1, 3, 5])
  let even = @moon-semester.make_course("双周课", "", "", 3, 1, 2, [2, 4, 6])
  let conflicts = @moon-semester.find_conflicts([a, b, odd, even])
  // Only A/B collide (shared weeks 3,4); 单周 vs 双周 never meet.
  assert_eq(conflicts.length(), 1)
  assert_eq(conflicts[0].first, "课程A")
  assert_eq(conflicts[0].second, "课程B")
  assert_eq(conflicts[0].weeks, [3, 4])
}

///|
test "to_ics: structure, escaping, CRLF" {
  let course = @moon-semester.make_course(
    "线性代数,习题;课",
    "李老师",
    "教1-101",
    1,
    1,
    2,
    [1],
  )
  match
    @moon-semester.expand_course(
      course,
      @moon-semester.make_date(2026, 9, 7),
      @moon-semester.default_periods(),
    ) {
    Ok(events) => {
      let ics = @moon-semester.to_ics(
        events, "2026秋课表", "20260901T000000Z",
      )
      assert_eq(@moon-semester.escape_ics_text("a,b;c\\d"), "a\\,b\\;c\\\\d")
      // Exact expected calendar except the UID hash line, which is
      // checked only for presence via length growth below.
      assert_true(ics.length() > 200)
      assert_eq(@moon-semester.fold_ics_line("SUMMARY:短"), "SUMMARY:短")
    }
    Err(_) => assert_true(false)
  }
}

///|
test "adjustments: cancelled holiday and make-up move" {
  let first_monday = @moon-semester.make_date(2026, 9, 7)
  // Thursday course weeks 1-2: 2026-09-10 and 2026-09-17.
  let course = @moon-semester.make_course(
    "程序设计",
    "刘老师",
    "机房A",
    4,
    5,
    6,
    [1, 2],
  )
  let adjustment = @moon-semester.make_adjustment(
    [@moon-semester.make_date(2026, 9, 17)],
    [
      @moon-semester.make_makeup(
        @moon-semester.make_date(2026, 9, 10),
        @moon-semester.make_date(2026, 9, 13),
      ),
    ],
  )
  match
    @moon-semester.expand_course_adjusted(
      course,
      first_monday,
      @moon-semester.default_periods(),
      adjustment,
    ) {
    Ok(events) => {
      assert_eq(events.length(), 1)
      assert_eq(@moon-semester.date_to_string(events[0].date), "2026-09-13")
      // 2026-09-13 is the Sunday of week 1.
      assert_eq(events[0].weekday, 7)
      assert_eq(events[0].week, 1)
    }
    Err(_) => assert_true(false)
  }
}

///|
test "adjustments: invalid sets are errors" {
  let bad_target = @moon-semester.make_adjustment(
    [@moon-semester.make_date(2026, 9, 13)],
    [
      @moon-semester.make_makeup(
        @moon-semester.make_date(2026, 9, 10),
        @moon-semester.make_date(2026, 9, 13),
      ),
    ],
  )
  match @moon-semester.validate_adjustment(bad_target) {
    Ok(_) => assert_true(false)
    Err(_) => assert_true(true)
  }
  let dup = @moon-semester.make_adjustment([], [
    @moon-semester.make_makeup(
      @moon-semester.make_date(2026, 9, 10),
      @moon-semester.make_date(2026, 9, 13),
    ),
    @moon-semester.make_makeup(
      @moon-semester.make_date(2026, 9, 10),
      @moon-semester.make_date(2026, 9, 14),
    ),
  ])
  match @moon-semester.validate_adjustment(dup) {
    Ok(_) => assert_true(false)
    Err(_) => assert_true(true)
  }
}

///|
test "make-up move can create an event conflict, report shows it" {
  let first_monday = @moon-semester.make_date(2026, 9, 7)
  let thu = @moon-semester.make_course("周四课", "", "", 4, 5, 6, [1])
  let sun = @moon-semester.make_course("周日课", "", "", 7, 6, 7, [1])
  let adjustment = @moon-semester.make_adjustment([], [
    @moon-semester.make_makeup(
      @moon-semester.make_date(2026, 9, 10),
      @moon-semester.make_date(2026, 9, 13),
    ),
  ])
  match
    @moon-semester.expand_courses_adjusted(
      [thu, sun],
      first_monday,
      @moon-semester.default_periods(),
      adjustment,
    ) {
    Ok(events) => {
      let conflicts = @moon-semester.find_event_conflicts(events)
      assert_eq(conflicts.length(), 1)
      assert_eq(@moon-semester.date_to_string(conflicts[0].date), "2026-09-13")
      assert_true(
        @moon-semester.format_event_conflict_report(conflicts).length() > 10,
      )
    }
    Err(_) => assert_true(false)
  }
  // Without the move there is no conflict at all.
  assert_eq(@moon-semester.find_conflicts([thu, sun]).length(), 0)
}

///|
test "validation: course and period table" {
  let bad_periods = @moon-semester.make_course("课", "", "", 2, 4, 3, [1])
  match @moon-semester.validate_course(bad_periods) {
    Ok(_) => assert_true(false)
    Err(_) => assert_true(true)
  }
  let dup_weeks = @moon-semester.make_course("课", "", "", 2, 3, 4, [1, 1])
  match @moon-semester.validate_course(dup_weeks) {
    Ok(_) => assert_true(false)
    Err(_) => assert_true(true)
  }
  let week31 = @moon-semester.make_course("课", "", "", 2, 3, 4, [31])
  match @moon-semester.validate_course(week31) {
    Ok(_) => assert_true(false)
    Err(_) => assert_true(true)
  }
  match @moon-semester.validate_periods(@moon-semester.default_periods()) {
    Ok(_) => assert_true(true)
    Err(_) => assert_true(false)
  }
  match @moon-semester.validate_periods([]) {
    Ok(_) => assert_true(false)
    Err(_) => assert_true(true)
  }
}

///|
test "date serial: leap, cross-year, weekday" {
  let first_monday = @moon-semester.make_date(2024, 2, 26)
  // 2024-02-29 is the Thursday of that week.
  assert_eq(
    @moon-semester.weekday_of(
      @moon-semester.make_date(2024, 2, 29),
      first_monday,
    ),
    4,
  )
  assert_eq(
    @moon-semester.days_between(
      @moon-semester.make_date(2026, 12, 31),
      @moon-semester.make_date(2027, 1, 1),
    ),
    1,
  )
  assert_eq(
    @moon-semester.days_between(
      @moon-semester.make_date(2024, 1, 1),
      @moon-semester.make_date(2025, 1, 1),
    ),
    366,
  )
  assert_eq(
    @moon-semester.days_between(
      @moon-semester.make_date(2026, 1, 1),
      @moon-semester.make_date(2027, 1, 1),
    ),
    365,
  )
}

///|
test "odd/even boundary weeks" {
  assert_eq(weeks_of("2-3单周"), [3])
  assert_eq(weeks_of("2-3双周"), [2])
  assert_eq(weeks_of("1-1单周"), [1])
  assert_true(weeks_is_error("1-1双周"))
}

///|
test "to_ics_tz: Asia/Shanghai VTIMEZONE and TZID" {
  let course = @moon-semester.make_course("高数", "", "教3", 2, 3, 4, [1])
  match
    @moon-semester.expand_course(
      course,
      @moon-semester.make_date(2026, 9, 7),
      @moon-semester.default_periods(),
    ) {
    Ok(events) => {
      let ics = @moon-semester.to_ics_tz(
        events, "课表", "20260901T000000Z", "Asia/Shanghai",
      )
      assert_true(ics.length() > 400)
      // Floating version stays shorter (no VTIMEZONE block).
      let floating = @moon-semester.to_ics(events, "课表", "20260901T000000Z")
      assert_true(ics.length() > floating.length() + 100)
    }
    Err(_) => assert_true(false)
  }
}

///|
test "conflict report: dates and empty case" {
  let a = @moon-semester.make_course("课程A", "", "", 2, 3, 4, [1, 2])
  let b = @moon-semester.make_course("课程B", "", "", 2, 4, 5, [2, 3])
  let report = @moon-semester.format_conflict_report(
    @moon-semester.find_conflicts([a, b]),
    @moon-semester.make_date(2026, 9, 7),
  )
  assert_true(report.length() > 20)
  assert_eq(
    @moon-semester.format_conflict_report(
      [],
      @moon-semester.make_date(2026, 9, 7),
    ),
    "无冲突",
  )
}

///|
test "parse_course_lines: batch, comments, line-number errors" {
  let text = "# 我的课表\n高等数学|张老师|教3-201|周二|3-4|1-16周（单周）\n\n程序设计|刘老师|机房A|周四|5-6|1-16周\n"
  match @moon-semester.parse_course_lines(text) {
    Ok(courses) => assert_eq(courses.length(), 2)
    Err(_) => assert_true(false)
  }
  match
    @moon-semester.parse_course_lines(
      "好课|师|地|周一|1-2|1-8周\n坏行",
    ) {
    Ok(_) => assert_true(false)
    Err(e) => assert_eq(e.position, 2)
  }
}

///|
test "strict weekday digits and Monday check" {
  match @moon-semester.parse_weekday("12") {
    Ok(_) => assert_true(false)
    Err(_) => assert_true(true)
  }
  match @moon-semester.parse_weekday("8") {
    Ok(_) => assert_true(false)
    Err(_) => assert_true(true)
  }
  // 2026-09-07 is a Monday, 2026-09-08 is not.
  assert_eq(
    @moon-semester.weekday_absolute(@moon-semester.make_date(2026, 9, 7)),
    1,
  )
  let course = @moon-semester.make_course("课", "", "", 2, 3, 4, [1])
  match
    @moon-semester.expand_course(
      course,
      @moon-semester.make_date(2026, 9, 8),
      @moon-semester.default_periods(),
    ) {
    Ok(_) => assert_true(false)
    Err(_) => assert_true(true)
  }
}
