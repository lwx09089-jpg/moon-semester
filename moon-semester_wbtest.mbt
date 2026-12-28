// White-box tests: internal helpers and invariants.
// Public behavior belongs in `moon-semester_test.mbt`.

///|
test "normalize_week_codes: parity and full-width" {
  let (codes, parity) = normalize_week_codes("第１－１６周（单周）")
  assert_eq(parity, 1)
  assert_eq(codes, [49, 45, 49, 54]) // "1-16"
  let (_, parity2) = normalize_week_codes("2-16双周")
  assert_eq(parity2, 2)
  let (_, parity3) = normalize_week_codes("1-16")
  assert_eq(parity3, 0)
}

///|
test "sort_ints and contains_int" {
  let xs = [5, 1, 4, 1, 3]
  sort_ints(xs)
  assert_eq(xs, [1, 1, 3, 4, 5])
  assert_true(contains_int(xs, 4))
  assert_true(!contains_int(xs, 2))
}

///|
test "days_in_month table" {
  assert_eq(days_in_month(2026, 1), 31)
  assert_eq(days_in_month(2026, 4), 30)
  assert_eq(days_in_month(2024, 2), 29)
  assert_eq(days_in_month(2026, 2), 28)
  assert_eq(days_in_month(2026, 13), 0)
}

///|
test "date_add_days round trip" {
  let start = make_date(2026, 9, 7)
  assert_eq(date_add_days(date_add_days(start, 100), -100), start)
}

///|
test "fold_ics_line: 75-octet limit with Chinese text" {
  // "SUMMARY:" is 8 octets; each Chinese char is 3 octets.
  // 8 + 22*3 = 74 fits, the 23rd char must fold.
  let name = "课课课课课课课课课课课课课课课课课课课课课课课"
  let folded = fold_ics_line("SUMMARY:\{name}")
  let expected_first = "SUMMARY:课课课课课课课课课课课课课课课课课课课课课课"
  assert_eq(folded, "\{expected_first}\r\n 课")
}

///|
test "stable_hash is deterministic and positive" {
  assert_eq(stable_hash("高等数学"), stable_hash("高等数学"))
  assert_true(stable_hash("高等数学") >= 0)
  assert_true(stable_hash("高等数学") != stable_hash("大学物理"))
}

///|
test "extract_numbers handles full-width digits" {
  assert_eq(extract_numbers("第３－４节"), [3, 4])
  assert_eq(extract_numbers("无数字"), [])
}
