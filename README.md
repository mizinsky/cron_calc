# CronCalc

[![Gem Version](https://badge.fury.io/rb/cron_calc.svg)](https://rubygems.org/gems/cron_calc)
[![CI](https://github.com/mizinsky/cron_calc/actions/workflows/main.yml/badge.svg)](https://github.com/mizinsky/cron_calc/actions/workflows/main.yml)

**CronCalc** calculates when cron jobs run. Give it a cron expression and it tells you:

- the **next** and the **last** runs, before or after any time,
- **all** runs in a period,
- whether the job runs at a given time,
- in **any time zone**, including the days when the clock changes for daylight saving time.

It follows the rules of cron itself (Vixie cron and cronie): it combines the day of month with the day of week, and handles skipped and repeated times, the way cron does.

CronCalc has no dependencies. It needs the [tzinfo](https://github.com/tzinfo/tzinfo) gem only for zone names such as `Europe/Warsaw`, and Rails apps already have it.

## Installation

    $ bundle add cron_calc

or

    $ gem install cron_calc

CronCalc 2 needs Ruby 3.2 or newer.

## Usage

```ruby
require 'cron_calc'

cron = CronCalc.new('30 9 * * MON-FRI', time_zone: 'Europe/Warsaw')

cron.next(after: Time.utc(2025, 1, 1))
# => 2025-01-01 09:30:00 +0100

cron.next(3, after: Time.utc(2025, 1, 1))
# => [2025-01-01 09:30:00 +0100, 2025-01-02 09:30:00 +0100, 2025-01-03 09:30:00 +0100]

cron.last(before: Time.utc(2025, 1, 1))
# => 2024-12-31 09:30:00 +0100

cron.in(Date.new(2025, 1, 1)..Date.new(2025, 1, 3))
# => [2025-01-01 09:30:00 +0100, 2025-01-02 09:30:00 +0100, 2025-01-03 09:30:00 +0100]

cron.match?(Time.utc(2025, 1, 2, 8, 30, 45))
# => true
```

The runs are `Time` objects in the time zone of the expression. Without `time_zone:`, that is the system time zone.

### `#next` and `#last`

`next` returns the first run strictly after a time, and `last` the latest run strictly before it. The time is `Time.now` by default.

- Without a count, they return a `Time`, or `nil` if the job never runs.
- With a count, they return an `Array` of that many runs, or fewer if there are not that many.

`last` returns the latest run first.

```ruby
cron.next                                  # the next run from now
cron.next(after: Time.utc(2025, 1, 1))     # => 2025-01-01 09:30:00 +0100
cron.last(2, before: Time.utc(2025, 1, 1)) # => [2024-12-31 09:30:00 +0100, 2024-12-30 09:30:00 +0100]

CronCalc.new('0 0 30 2 *').next            # => nil (February 30th never comes)
CronCalc.new('0 0 30 2 *').next(5)         # => []
```

There is no limit on how far ahead or back they look: `CronCalc.new('0 12 29 2 *').next` finds the next leap day, however far away it is. Expressions that never match, such as `0 0 30 2 *`, are recognized quickly.

### `#in`

`in` returns all runs in a period, in order. Give the period as a range:

- of times: `a..b` includes the end, `a...b` excludes it;
- of dates: these are whole days in the time zone of the expression, so `Date.new(2025, 1, 1)..Date.new(2025, 1, 31)` covers January.

```ruby
cron.in(Time.utc(2025, 1, 2, 8, 30)..Time.utc(2025, 1, 3, 8, 30))
# => [2025-01-02 09:30:00 +0100, 2025-01-03 09:30:00 +0100]

cron.in(Time.utc(2025, 1, 2, 8, 30)...Time.utc(2025, 1, 3, 8, 30))
# => [2025-01-02 09:30:00 +0100]
```

### `#each` and `#reverse_each`

`each` yields every run after a time, without an end, and `reverse_each` every run before it, the latest first. Without a block they return an `Enumerator`, so you can search lazily:

```ruby
# The next three Friday the 13ths
CronCalc.new('0 0 13 * *', time_zone: 'UTC').each(after: Time.utc(2025, 1, 1)).lazy.select(&:friday?).first(3)
# => [2025-06-13 00:00:00 UTC, 2026-02-13 00:00:00 UTC, 2026-03-13 00:00:00 UTC]

CronCalc.new('@monthly', time_zone: 'UTC').reverse_each(before: Time.utc(2025, 1, 1)).first(2)
# => [2024-12-01 00:00:00 UTC, 2024-11-01 00:00:00 UTC]
```

### `#match?`

`match?` tells whether the job runs in the minute of a time. Seconds are ignored.

```ruby
cron.match?(Time.utc(2025, 1, 2, 8, 30, 45)) # => true
cron.match?(Time.utc(2025, 1, 4, 8, 30))     # => false, a Saturday
```

### Times and dates

Wherever a method takes a time, it accepts:
- a `Time`, in any time zone;
- an `ActiveSupport::TimeWithZone`, such as `Time.current` in Rails;
- a `DateTime`;
- a `Date`, which stands for the start of that day in the time zone of the expression.

### Validation and errors

An invalid expression or time zone raises `CronCalc::Error`. The message says what is wrong:

```ruby
CronCalc.new('0 25 * * *')
# => CronCalc::Error: Invalid cron expression "0 25 * * *": 25 is out of range 0-23 in the hour field

CronCalc.new('5/15 * * * *')
# => CronCalc::Error: Invalid cron expression "5/15 * * * *": a step needs * or a range before it, e.g. */15 or 0-30/15, not 5/15 in the minute field

CronCalc.valid?('*/15 * * * *') # => true
CronCalc.valid?('*/0 * * * *')  # => false
```

An expression is immutable (frozen), so you can parse it once and share it between threads.

## Time zones

The `time_zone:` option sets the zone in which the expression is read and in which the results are returned:

| `time_zone:` | Example |
|---|---|
| `nil` (the default) | the system time zone (`ENV['TZ']`) |
| a UTC offset | `'+09:00'`, `'-03:30'`, `'UTC'` |
| a zone name (needs the tzinfo gem) | `'Europe/Warsaw'`, `'America/New_York'` |
| a `TZInfo::Timezone` | `TZInfo::Timezone.get('Asia/Tokyo')` |
| an `ActiveSupport::TimeZone` | `Time.zone`, `ActiveSupport::TimeZone['Berlin']` |

```ruby
CronCalc.new('0 9 * * *', time_zone: '+09:00').next(after: Time.utc(2025, 1, 1))
# => 2025-01-02 09:00:00 +0900

CronCalc.new('0 9 * * *', time_zone: 'America/New_York').next(after: Time.utc(2025, 7, 1))
# => 2025-07-01 09:00:00 -0400

# In Rails, read the expression in the time zone of the app:
CronCalc.new('0 9 * * *', time_zone: Time.zone).next
```

## Cron syntax

An expression has five fields, separated by spaces or tabs:

```
┌───────────── minute (0-59)
│ ┌─────────── hour (0-23)
│ │ ┌───────── day of month (1-31)
│ │ │ ┌─────── month (1-12 or JAN-DEC)
│ │ │ │ ┌───── day of week (0-7 or SUN-SAT; 0 and 7 are Sunday)
│ │ │ │ │
* * * * *
```

Each field is a list of one or more elements, separated by commas:

| Element | Meaning | Example |
|---|---|---|
| `*` | every value | `*` |
| a value | that value | `5`, `MON`, `jan` |
| a range | the values from one to another | `1-5`, `MON-FRI`, `FRI-SUN` |
| a step | every n-th value of `*` or of a range | `*/15`, `0-30/10`, `MON-FRI/2` |
| a list | the values of all its elements | `1,15,30-35`, `*/20,5` |

Names of months and days of the week are three letters long, in any case. Predefined definitions are also accepted:

| Definition | Same as |
|---|---|
| `@yearly`, `@annually` | `0 0 1 1 *` |
| `@monthly` | `0 0 1 * *` |
| `@weekly` | `0 0 * * 0` |
| `@daily`, `@midnight` | `0 0 * * *` |
| `@hourly` | `0 * * * *` |

CronCalc rejects syntax that cron does not have, or that cannot be calculated:
- the extensions of other schedulers, such as seconds, years, `L`, `W`, `#` and `?` (Quartz);
- random values `~` (cronie);
- `@reboot`, which runs when cron starts;
- a step after a single value, such as `5/15`;
- reversed ranges, such as `10-5`.

## How cron runs jobs

CronCalc follows cron's own rules, so its results match what cron does.

### Day of month and day of week

When **both** day fields are restricted, a job runs on days that match **either** of them:

```ruby
CronCalc.new('0 0 13 * FRI', time_zone: 'UTC').next(4, after: Time.utc(2025, 1, 1))
# => [2025-01-03 00:00:00 UTC, 2025-01-10 00:00:00 UTC, 2025-01-13 00:00:00 UTC, 2025-01-17 00:00:00 UTC]
#    every Friday, and the 13th
```

When one of them is `*`, only the other one counts:

```ruby
CronCalc.new('0 0 13 * *').next   # the 13th of every month
CronCalc.new('0 0 * * FRI').next  # every Friday
```

Cron cannot express "only on Friday the 13th". To find such days, match one field and filter by the other (see [`#each`](#each-and-reverse_each)).

As in cron, what counts is whether a field **starts** with `*`, not which days it allows. When one of the day fields starts with `*`, a day must match both of them, so `0 0 */2 * FRI` runs on Fridays that fall on odd days. When neither does, a day may match either, so `0 0 1-31 * FRI` runs every day.

### Daylight saving time

When the clock skips forward, for example from 02:00 to 03:00:
- a job set for a skipped time runs once, right after the change;
- jobs whose minute or hour field starts with `*` (such as `30 * * * *`) just skip the missing times.

```ruby
CronCalc.new('30 2 * * *', time_zone: 'Europe/Warsaw').in(Date.new(2025, 3, 29)..Date.new(2025, 3, 31))
# => [2025-03-29 02:30:00 +0100, 2025-03-30 03:00:00 +0200, 2025-03-31 02:30:00 +0200]

CronCalc.new('30 * * * *', time_zone: 'Europe/Warsaw').in(Time.utc(2025, 3, 30, 0)..Time.utc(2025, 3, 30, 1, 30))
# => [2025-03-30 01:30:00 +0100, 2025-03-30 03:30:00 +0200]
```

When the clock goes back, for example from 03:00 to 02:00:
- a job set for a repeated time runs once, the first time;
- jobs whose minute or hour field starts with `*` run again in the repeated hour.

```ruby
CronCalc.new('30 2 * * *', time_zone: 'Europe/Warsaw').in(Date.new(2025, 10, 26)..Date.new(2025, 10, 26))
# => [2025-10-26 02:30:00 +0200]

CronCalc.new('30 * * * *', time_zone: 'Europe/Warsaw').in(Time.utc(2025, 10, 26, 0)..Time.utc(2025, 10, 26, 1, 30))
# => [2025-10-26 02:30:00 +0200, 2025-10-26 02:30:00 +0100]
```

The same rules apply to any change of the clock: changes of 30 minutes (Lord Howe Island), changes at midnight (Chile), and even a day skipped entirely (Samoa, 2011). Cron itself, though, takes a change of more than 3 hours for a correction of the clock and just goes on from the new time, so it would not run the jobs of the skipped day.

## Upgrading from 1.x

Version 2.0 keeps the cron syntax and the `in`, `next` and `last` methods, with these changes:

| | 1.x | 2.0 |
|---|---|---|
| Ruby | 2.6 or newer | 3.2 or newer |
| `next` and `last` without a count | an `Array` with one `Time` | a `Time`, or `nil` |
| A run at exactly `after:` or `before:` | included | excluded |
| `max_years:` | how far `next` and `last` look (5 years by default) | removed: they look as far as needed |
| Both day fields restricted, e.g. `0 0 13 * FRI` | days that match both (Friday the 13th) | days that match either, as in cron (Fridays and 13ths) |
| Time zone | the system time zone | the `time_zone:` option (the system time zone by default) |
| Daylight saving time | as Ruby normalizes local times | as cron runs jobs |
| `CronCalc::Error` | a `RuntimeError` | a `StandardError` |
| Reversed ranges, e.g. `10-5` | accepted, matched nothing | rejected |
| Ranges ending on Sunday, e.g. `FRI-SUN` | accepted, matched nothing | Friday to Sunday |
| `cron_string` | the expression with `@daily` and the like expanded | the expression as given |
| `cron_parts`, `RANGE`, `WDAYS`, `MONTHS` | public | removed |

To upgrade:
- Replace `cron.next.first` with `cron.next`, and `cron.last.first` with `cron.last`.
- Drop `max_years:`.
- For Friday the 13th and similar, see [Day of month and day of week](#day-of-month-and-day-of-week).
- Rescue `CronCalc::Error` rather than `RuntimeError`.

New in 2.0:
- `each`, `reverse_each`, `match?` and `CronCalc.valid?`;
- date ranges in `in`;
- time zones and daylight saving time;
- more syntax: `7` for Sunday, names in any case, steps over ranges (`0-30/10`), ranges ending on Sunday (`FRI-SUN`), and several spaces or tabs between fields.

## Development

After checking out the repository, run `bundle install`, then `bundle exec rake` to run the tests (with and without ActiveSupport), RuboCop and the validation of the RBS signatures in `sig/`.

## Contributing

Bug reports and pull requests are welcome on GitHub at https://github.com/mizinsky/cron_calc.

You can also read the [article about CronCalc](https://medium.com/@mizinsky/calculate-your-cron-occurrences-with-ease-adf4219933fa), written for version 1.

## License

The gem is available as open source under the terms of the [MIT License](https://opensource.org/licenses/MIT).
