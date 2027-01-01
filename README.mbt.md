# moon-semester

**中国高校学期课表引擎**：把教务系统里「第 1-16 周（单周）、周二第 3-4 节」
这类课表文本解析、展开成具体日期事件，检测课程冲突，并导出可导入手机
日历的 `.ics` 文件。纯 MoonBit、零依赖，wasm / wasm-gc / js / native
四目标同一份代码。

**A semester timetable engine for Chinese universities.** It parses
timetable text such as `1-16周（单周）` (odd weeks) and `周二第3-4节`
(Tuesday, periods 3-4), expands it into concrete dated events for a
semester, detects course conflicts, and exports an `.ics` calendar
that imports into phone/desktop calendar apps. Pure MoonBit, zero
dependencies, one codebase for wasm / wasm-gc / js / native.

## 为什么做这个 / Why

每学期开学，学生都要把教务系统的课表手动录进手机日历。单双周、节次
时间、学期起始周是中国高校特有的语义：通用 iCalendar/RRULE 库能表达
「每周二」，却不懂「1-16 周（单周）第 3-4 节」是什么意思。
moon-semester 只做这一层语义转换，边界清晰、可测、可复用。

Every semester, students re-type their 教务系统 timetable into a phone
calendar. Odd/even teaching weeks （单双周）, period numbers （节次） and
the semester start week are semantics specific to Chinese
universities; generic iCalendar libraries do not understand them.
This library implements exactly that layer — nothing more.

## 快速开始 / Quick start

需要 MoonBit 工具链（`moon`，moonc >= 1.0.0-rc3）。安装工具链见 https://www.moonbitlang.com/download ，然后克隆仓库，在项目根目录：

```bash
moon run cmd/main   # 运行示例：解析虚构课表、展开、查冲突、打印 .ics
moon test           # 运行全部单元测试（黑盒 + 白盒）
moon check          # 类型检查
moon fmt            # 格式化
```

示例输出（节选，首次运行后以实际输出为准）：

```text
共展开 44 次课，前 6 次：
  2026-09-08 周二 10:00-11:40 高等数学 @教3-201 （第1周）
  2026-09-10 周四 14:00-15:40 程序设计 @机房A （第1周）
  ...
冲突检测：1 处
  程序设计 与 实验课 在星期4 冲突
    第 5 周
    ...
---- timetable.ics ----
BEGIN:VCALENDAR
VERSION:2.0
...
```

注意示例中「高等数学（单周）」与「大学物理（双周）」同在周二 3-4 节，
但单双周永不相遇，因此不报冲突；这正是人工核对课表最容易误判的情形。

## 输入格式 / Input format

每门课一行，6 个字段以 `|`（或全角 `｜`）分隔：

```text
课程名|教师|地点|星期|节次|周次
高等数学|张老师|教3-201|周二|3-4|1-16周（单周）
大学物理|王老师|教2-105|周二|3-4|2-16周（双周）
程序设计|刘老师|机房A|周四|5-6|1-16周
```

- 星期：`周一`…`周日`/`周天`、`星期二`、或数字 `1`…`7`（1=周一）。
- 节次：`3-4`、`第3-4节`、`3,4` 或单节 `5`。
- 周次：`1-16`、`1-16周（单周）`、`2-16双周`、`1,3,5-8`，
  支持全角数字/标点（`第１－１６周`）、`~`/`—`/`至` 等分隔符与空格容错。
  周次上限 30、节次上限 20，超出或写反（如 `5-2`）会返回带位置的错误。
- 教师、地点可为空。不抓取各校教务 HTML——格式由使用者粘贴整理，
  这是刻意划定的边界（见「设计取舍」）。

## 作为库使用 / Library usage

发布到 mooncakes 后（模块名以仓库 `moon.mod` 为准）：

```bash
moon add lwx09089-jpg/moon-semester
```

在你的包的 `moon.pkg` 中导入，然后调用公开 API。核心流程：

```text
parse_course_line(line)            -> Result[Course, ParseError]
expand_courses(courses, first_monday, default_periods())
                                   -> Result[Array[Event], ParseError]
find_conflicts(courses)            -> Array[Conflict]
expand_courses_adjusted(courses, first_monday, periods, adjustment)
                                   -> Result[Array[Event], ParseError]
to_ics_tz(events, "2026秋课表", "20260901T000000Z", "Asia/Shanghai")
                                   -> String
```

`first_monday` 是第 1 教学周的周一日期，用 `make_date(2026, 9, 7)`
构造。节次时间表是数据而非逻辑：`default_periods()` 给出一套常见
12 节作息，各校不同请传入自己的 `Array[PeriodTime]`。

## API 一览 / API reference

| 函数 | 说明 |
|---|---|
| `parse_weeks(String) -> Result[Array[Int], ParseError]` | 周次表达式 → 排序去重的周次列表 |
| `parse_weekday(String) -> Result[Int, ParseError]` | `周二`/`星期二`/`2` → 1..7 |
| `parse_period_range(String) -> Result[(Int, Int), ParseError]` | `第3-4节` → `(3, 4)` |
| `parse_course_line(String) -> Result[Course, ParseError]` | 一行课表文本 → `Course` |
| `expand_course / expand_courses` | 按学期起始周一展开为具体 `Event` 列表（已排序） |
| `find_conflicts(Array[Course]) -> Array[Conflict]` | 同星期、节次重叠且周次有交集的课程对（含冲突周次） |
| `to_ics / to_ics_tz(events, name, dtstamp, tzid)` | RFC 5545 子集 `.ics`（CRLF、转义、75 字节折行；`Asia/Shanghai` 带 VTIMEZONE，空 tzid 为浮动时间） |
| `parse_course_lines(String)` | 整张课表批量解析，跳过空行/`#` 注释，错误带行号 |
| `make_adjustment(cancelled, makeups)` / `expand_*_adjusted` | 调休/停课：取消日期跳过、补课移到目标日（星期随新日期） |
| `find_event_conflicts(events)` | 具体日期+时钟重叠冲突（抓调休撞课） |
| `format_conflict_report / format_event_conflict_report` | 带具体日期的人读冲突报告 |
| `validate_course / validate_periods / validate_adjustment` | 手工构造数据的校验（节次顺序、周次去重、节次表合法性等） |
| `weekday_absolute / weekday_of / days_between` | 绝对星期与日期差（闰年/跨年精确） |
| `escape_ics_text / fold_ics_line` | ICS 文本转义与折行 |
| `date_add_days / date_to_string / time_to_string` | 日期算术与格式化（闰年正确） |
| `default_periods() -> Array[PeriodTime]` | 常见 12 节作息表 |
| `make_date / make_time / make_course` | 便利构造器 |
| `is_leap_year / days_in_month / is_valid_date` | 日期校验 |

类型：`Date`、`TimeOfDay`、`PeriodTime`、`Course`、`Event`、
`Conflict`、`ParseError`（含 `message` 与字符 `position`）。
错误以 `Result` 返回而非抛出，方便把错误信息直接展示给粘贴课表的学生。

## 设计取舍 / Design decisions

1. **纯逻辑、零 I/O**：库不读文件、不读系统时钟（ICS 的 `DTSTAMP`
   由调用方传入），因此四目标行为一致、测试完全确定性。
2. **展开而非 RRULE**：每个具体上课日生成一个 `VEVENT`。单双周
   用 RRULE 需要 `INTERVAL=2` 加例外日期，容易在不同日历 App
   里表现不一致；展开后语义最直白，文件略大但一学期仅数百事件。
3. **时间可选带时区**：默认浮动本地时间
   `DTSTART:20260908T100000`（校园本地语义）；需要旅行不错位时
   用 `to_ics_tz(..., "Asia/Shanghai")` 输出 VTIMEZONE + TZID。
4. **手写解析器而非正则**：MoonBit core 无正则；先把全角/装饰
   字符规范化为字符码数组，再做小解析器，错误位置可定位。
5. **不做教务抓取、不内置调休数据库**：各校系统与每学期通知
   差异无底洞；调休/停课作为可选输入数据传入
   （`ScheduleAdjustment`），库只负责正确应用它。

更完整的设计说明见 `docs/DESIGN.md`。

## 测试 / Tests

```bash
moon test
```

- 黑盒测试 `moon-semester_test.mbt`：只用公开 API，覆盖周次解析
  （单双周/列表/全角/错误路径）、整行解析、闰年与跨月展开、
  单双周不冲突、ICS 转义。
- 白盒测试 `moon-semester_wbtest.mbt`：规范化、排序、75 字节折行
  （中文按 UTF-8 字节计）、UID 哈希确定性等内部不变量。

## 路线图 / Roadmap

- [x] 调休/停课日期排除与补课移动（含调休撞课检测）
- [ ] 考试周事件与自定义事件合并导出
- [ ] 教务导出 CSV 的列映射预设
- [ ] JSON 输入/输出
- [ ] 提供 js 目标的浏览器演示页

## 许可证与原创声明 / License

Apache-2.0，见 `LICENSE`。本项目为原创实现，未移植或复制其他
项目代码；`.ics` 输出遵循 RFC 5545 公开标准。
