///|
/// moon-semester: a Chinese university semester timetable engine.
///
/// Pipeline: parse timetable text (`parse_weeks`, `parse_course_line`)
/// -> expand against the Monday of teaching week 1 (`expand_courses`)
/// -> detect collisions (`find_conflicts`) -> export `.ics`
/// (`to_ics`) for import into phone/desktop calendar apps.
///
/// The library is pure MoonBit with zero dependencies and no I/O,
/// so the same code runs on the wasm, wasm-gc, js and native
/// targets. File reading/writing is left to the caller; see
/// `cmd/main` for a runnable example.
///
/// File map:
/// - `types.mbt`    Date / Course / Event / Conflict / ParseError
/// - `weeks.mbt`    周次 / 星期 / 节次 text parsing
/// - `semester.mbt` date arithmetic, expansion, conflict detection
/// - `ics.mbt`      RFC 5545 subset export

///|
/// Library version, kept in sync with `moon.mod`.
pub const VERSION : String = "0.1.0"
