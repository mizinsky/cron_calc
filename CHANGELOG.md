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
