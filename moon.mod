// Learn more about moon.mod configuration:
// https://docs.moonbitlang.com/en/latest/toolchain/moon/module.html
//
// To add a dependency, run this command in your terminal:
//   moon add moonbitlang/x
//
// Or manually declare it in `import`, for example:
// import {
//   "moonbitlang/x@0.4.6",
// }

name = "lwx09089-jpg/moon-semester"

version = "0.2.0"

readme = "README.mbt.md"

repository = "https://github.com/lwx09089-jpg/moon-semester"

license = "Apache-2.0"

keywords = [ "timetable", "calendar", "ics", "education", "semester" ]

preferred_target = "wasm"

description = "Chinese university semester timetable engine: parse 周次/节次 text, expand to dated events, detect conflicts, export .ics"
