# Changelog

## 0.2.0

- 调休/停课：`ScheduleAdjustment`（取消日期 + 补课移动），
  `expand_course_adjusted / expand_courses_adjusted`，补课后
  星期随新日期、教学周不变；非法调整集（目标被取消、重复
  来源等）返回错误。
- 具体冲突检测 `find_event_conflicts`（抓调休撞课）与带日期的
  人读报告 `format_conflict_report / format_event_conflict_report`。
- ICS 可选时区 `to_ics_tz`：`Asia/Shanghai` 输出 VTIMEZONE +
  TZID，空 tzid 保持浮动时间。
- 校验补强：`validate_course / validate_periods /
  validate_adjustment`；展开时校验节次顺序、周次范围与去重、
  节次表合法性，且 `first_monday` 必须是周一。
- 整表批量解析 `parse_course_lines`（跳过空行/注释、错误带行号）；
  星期数字严格化（`12`/`8` 不再误读）。
- 日期工具 `date_to_serial / days_between / weekday_absolute /
  weekday_of`（闰年/跨年精确）。
- 测试 17 → 27；示例演示调休、冲突报告与时区 ICS。

## 0.1.0

- 周次表达式解析：`1-16`、单周/双周、列表、全角与多种分隔符容错，
  带位置的错误报告。
- 星期（周一..周日）与节次范围（第3-4节）解析，整行课表文本格式。
- 学期展开：按第 1 周周一展开为具体事件（闰年/跨月正确），
  节次时间表可配置，内置常见 12 节作息。
- 冲突检测：同星期、节次重叠、周次交集（含单双周不冲突）。
- `.ics` 导出：RFC 5545 子集，文本转义、CRLF、75 字节折行、
  确定性 UID。
- 示例程序 `cmd/main` 与黑盒/白盒单元测试。
