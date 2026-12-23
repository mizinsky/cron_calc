## [2.0.0] - 2026-12-23

Version 2.0 keeps the cron syntax and the `in`, `next` and `last` methods, but it is not backward compatible. See "Upgrading from 1.x" in the README.

### Breaking changes

- Require Ruby 3.2 or newer
- `next` and `last` without a count return a `Time`, or `nil` when there is no occurrence, instead of an array. With a count they still return an array
- `next` and `last` return only occurrences strictly after `after:` or before `before:`. An occurrence at exactly that time used to be included
- Remove the `max_years:` option of `next` and `last`. They look as far as needed, and stop when an expression can never match (e.g. `0 0 30 2 *`)
- When both the day of month and the day of week are restricted, a day matches if either of them matches, as in cron (`0 0 13 * FRI` runs on every Friday and on every 13th). When one of them starts with `*`, a day must match both
- Calculate occurrences around daylight saving time changes as cron runs jobs. A job set for a time that the clock skips runs right after the change. A job set for a repeated time runs once, unless its minute or hour field starts with `*`
- `CronCalc::Error` is a `StandardError` instead of a `RuntimeError`. Its messages explain what is invalid
- Reject reversed ranges such as `10-5`, which used to match nothing. Ranges that end on Sunday, such as `FRI-SUN`, used to match nothing too, and now run from Friday to Sunday
- `cron_string` returns the expression as given, without expanding predefined definitions
- Remove `cron_parts` and the constants `RANGE`, `WDAYS` and `MONTHS`

### New features

- Time zones: `CronCalc.new(expression, time_zone: ...)` accepts a UTC offset (`'+09:00'`), a zone name (`'Europe/Warsaw'`, with the tzinfo gem), a `TZInfo::Timezone` or an `ActiveSupport::TimeZone`. Occurrences are returned in that zone
- `each` and `reverse_each` yield occurrences without an end, or return an `Enumerator` (e.g. `cron.each.lazy.select(&:friday?).first(3)`)
- `match?(time)` tells whether the job runs in the minute of a time
- `CronCalc.valid?(expression)`
- `in` accepts a range of dates, which covers whole days in the time zone of the expression
- `after:`, `before:` and the bounds of `in` can also be a `Date` (the start of the day) or a `DateTime`
- Syntax: `7` for Sunday, month and day names in any case, steps over ranges (`0-30/10`, `MON-FRI/2`), ranges ending on Sunday (`FRI-SUN`), lists starting with `*` (`*,5`), and several spaces or tabs between fields
- Expressions are frozen, so they can be shared between threads
- RBS type signatures

### Improvements

- `next`, `last` and `in` are several times faster for jobs that run often, such as every minute or every weekday, as only the days around the given time are calculated
- Test on Ruby 3.2 to 4.0, also without ActiveSupport and in a system time zone far from UTC, and validate the RBS signatures in CI

## [1.1.0] - 2026-12-22

- Calculate occurrences much faster: times of day are generated only for matching days, e.g. `CronCalc.new('* * * * *').last` takes milliseconds instead of seconds
- Parse and validate cron expressions in one place instead of one large regular expression
- Reject `*/0` and day `0`. They used to raise an unrelated `ArgumentError`, and `*/0` never returned on Ruby 2.6
- Raise `CronCalc::Error` for invalid expressions, including `nil`. It is a `RuntimeError`, so existing `rescue RuntimeError` keeps working
- Accept a leading zero in any numeric field (e.g. `05`) and a step larger than the field's range (e.g. `*/60`)
- Support ranges with an excluded end (`a...b`) in `#in`
- Find occurrences near the period bounds when the bounds are given in another time zone
- Accept `ActiveSupport::TimeWithZone` bounds (e.g. `Time.zone.now` in Rails), which raised `TypeError` with ActiveSupport 8.1
- Document the cron syntax, the day of month and day of week matching and the `max_years` limit
- Test on Ruby 2.6 to 4.0

## [1.0.0] - 2023-12-28

- Add support for predefined definitions
- Add support for joining ,-

## [0.4.0] - 2023-12-22

- Added support for named months and wdays
- Keyword arguments: before:, after:

## [0.3.0] - 2023-12-22

- Added support for DOWs (wdays)

## [0.2.0] - 2023-12-19

- Added #next method
- Added #last method

## [0.1.0] - 2023-12-18

- Initial release
