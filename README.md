# CronCalc

[![Gem Version](https://badge.fury.io/rb/cron_calc.svg)](https://rubygems.org/gems/cron_calc)
[![CI](https://github.com/mizinsky/cron_calc/actions/workflows/main.yml/badge.svg)](https://github.com/mizinsky/cron_calc/actions/workflows/main.yml)
![Ruby 3.2+](https://img.shields.io/badge/ruby-3.2%2B-CC342D)
![No dependencies](https://img.shields.io/badge/dependencies-none-brightgreen)

**CronCalc** tells you when a cron job runs: the next runs, the last runs, all runs in a period, and whether it runs at a given time.

```ruby
cron = CronCalc.new('30 9 * * MON-FRI')   # at 09:30, Monday to Friday

cron.next                                # the next run
cron.last(3)                             # the last 3 runs
cron.in(Date.new(2025, 1, 1)..Date.new(2025, 1, 31))   # all runs in January 2025
cron.match?(Time.now)                    # does it run this minute?
```

- ✅ **Exactly like cron.** It follows the rules of cron itself (Vixie cron and cronie), including the surprising ones: how the [day of month and the day of week](#day-of-month-and-day-of-week) combine, and what happens when the clock changes for [daylight saving time](#daylight-saving-time).
- ✅ **No dependencies.** Plain Ruby 3.2 or newer, nothing else.
- ✅ **Fast.** Only the days around the given time are calculated, however far away the next run is.
- ✅ **Safe to share.** An expression is frozen: parse it once and use it in any thread.

**Contents:** [Installation](#installation) · [Quick start](#quick-start) · [Methods](#methods) · [Cron syntax](#cron-syntax) · [How cron runs jobs](#how-cron-runs-jobs) · [Time zones](#time-zones) · [Upgrading from 1.x](#upgrading-from-1x)

## Installation

```sh
bundle add cron_calc
```

or

```sh
gem install cron_calc
```

## Quick start

```ruby
require 'cron_calc'

cron = CronCalc.new('30 9 * * MON-FRI')

cron.next(after: Time.new(2025, 1, 1))
# => 2025-01-01 09:30:00 +0100

cron.next(3, after: Time.new(2025, 1, 1))
# => [2025-01-01 09:30:00 +0100, 2025-01-02 09:30:00 +0100, 2025-01-03 09:30:00 +0100]

cron.last(before: Time.new(2025, 1, 1))
# => 2024-12-31 09:30:00 +0100

cron.in(Date.new(2025, 1, 1)..Date.new(2025, 1, 3))
# => [2025-01-01 09:30:00 +0100, 2025-01-02 09:30:00 +0100, 2025-01-03 09:30:00 +0100]

cron.match?(Time.new(2025, 1, 2, 9, 30, 45))
# => true
```

> [!NOTE]
> Like cron, CronCalc reads the expression in the time zone of the machine, and returns the runs as `Time` objects in that zone. The examples in this README were run in `Europe/Warsaw` (UTC+01:00 in winter, UTC+02:00 in summer). See [Time zones](#time-zones).

## Methods

| Method | Returns | Example |
|---|---|---|
| [`next(after: Time.now)`](#next-and-last) | the first run after a time: a `Time`, or `nil` | `cron.next` |
| [`next(n, after: Time.now)`](#next-and-last) | the first `n` runs after a time: an `Array` | `cron.next(5)` |
| [`last(before: Time.now)`](#next-and-last) | the latest run before a time: a `Time`, or `nil` | `cron.last` |
| [`last(n, before: Time.now)`](#next-and-last) | the latest `n` runs before a time, the latest first | `cron.last(5)` |
| [`in(period)`](#in) | all runs in a period, in order | `cron.in(Date.today..Date.today + 6)` |
| [`match?(time)`](#match) | `true` if the job runs in the minute of a time | `cron.match?(Time.now)` |
| [`CronCalc.valid?(expression)`](#validation-and-errors) | `true` if the expression is valid | `CronCalc.valid?('*/5 * * * *')` |

### `#next` and `#last`

`next` returns the first run strictly **after** a time, and `last` the latest run strictly **before** it. The time is `Time.now` by default, and a run at exactly that time is in neither.

```
       cron.last(3, before: t)                         cron.next(3, after: t)
     3rd         2nd         1st                     1st         2nd         3rd
──────●───────────●───────────●───────────┼───────────●───────────●───────────●───────▶ time
  Mon 09:00   Tue 09:00   Wed 09:00       t       Thu 09:00   Fri 09:00   Sat 09:00
                                      Wed 12:00
```

- Without a count, they return a `Time`, or `nil` if the job never runs.
- With a count, they return an `Array` of that many runs, or fewer if there are not that many. `last` returns the latest run first.

```ruby
daily = CronCalc.new('0 9 * * *')
t = Time.new(2025, 1, 15, 12)

daily.next(3, after: t)
# => [2025-01-16 09:00:00 +0100, 2025-01-17 09:00:00 +0100, 2025-01-18 09:00:00 +0100]

daily.last(3, before: t)
# => [2025-01-15 09:00:00 +0100, 2025-01-14 09:00:00 +0100, 2025-01-13 09:00:00 +0100]

daily.next                           # the next run from now

CronCalc.new('0 0 30 2 *').next      # => nil (February 30th never comes)
CronCalc.new('0 0 30 2 *').next(5)   # => []
```

There is no limit on how far ahead or back they look: `CronCalc.new('0 12 29 2 *').next` finds the next leap day, however far away it is. Expressions that never match, such as `0 0 30 2 *`, are recognized quickly.

### `#in`

`in` returns all runs in a period, in order. Give the period as a range of times or of dates:

| Period | Covers |
|---|---|
| `from..to` | from `from` to `to`, both included |
| `from...to` | from `from` to `to`, `to` excluded |
| `Date.new(2025, 1, 1)..Date.new(2025, 1, 31)` | whole days: all of January, the 31st included |
| `Date.new(2025, 1, 1)...Date.new(2025, 2, 1)` | the same, as the 1st of February is excluded |

```ruby
cron.in(Time.new(2025, 1, 2, 9, 30)..Time.new(2025, 1, 3, 9, 30))
# => [2025-01-02 09:30:00 +0100, 2025-01-03 09:30:00 +0100]

cron.in(Time.new(2025, 1, 2, 9, 30)...Time.new(2025, 1, 3, 9, 30))
# => [2025-01-02 09:30:00 +0100]
```

A period needs a beginning and an end. For a number of runs from a time on, use `next(n)`.

### `#match?`

`match?` tells whether the job runs in the minute of a time. Seconds are ignored.

```ruby
cron.match?(Time.new(2025, 1, 2, 9, 30, 45)) # => true
cron.match?(Time.new(2025, 1, 4, 9, 30))     # => false, a Saturday
```

### Times and dates

Wherever a method takes a time, it accepts:

| You pass | It stands for |
|---|---|
| a `Time`, in any time zone | that moment |
| an `ActiveSupport::TimeWithZone`, such as `Time.current` in Rails | that moment |
| a `DateTime` | that moment |
| a `Date` | the start of that day in the system time zone |

Only the moment of a time counts, not its time zone: the expression is always read in the system time zone.

### Validation and errors

An invalid expression raises `CronCalc::Error`, a `RuntimeError`. The message says what is wrong:

```ruby
CronCalc.new('0 25 * * *')
# => CronCalc::Error: Invalid cron expression "0 25 * * *": 25 is out of range 0-23 in the hour field

CronCalc.new('5/15 * * * *')
# => CronCalc::Error: Invalid cron expression "5/15 * * * *": a step needs * or a range before it, e.g. */15 or 0-30/15, not 5/15 in the minute field

CronCalc.valid?('*/15 * * * *') # => true
CronCalc.valid?('*/0 * * * *')  # => false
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

For example, `30 9 * * MON-FRI` reads:

```
30 9 * * MON-FRI
│  │ │ │ └─────── on Monday to Friday
│  │ │ └───────── in any month
│  │ └─────────── on any day of the month
│  └───────────── at hour 9
└──────────────── at minute 30                   → at 09:30, Monday to Friday
```

Each field is a list of one or more elements, separated by commas:

| Element | Meaning | Example |
|---|---|---|
| `*` | every value | `*` |
| a value | that value | `5`, `MON`, `jan` |
| a range | the values from one to another | `1-5`, `MON-FRI`, `FRI-SUN` |
| a step | every n-th value of `*` or of a range | `*/15`, `0-30/10`, `MON-FRI/2` |
| a list | the values of all its elements | `1,15,30-35`, `*/20,5` |

Names of months and days of the week are three letters long, in any case.

### Predefined definitions

| Definition | Same as | Runs |
|---|---|---|
| `@yearly`, `@annually` | `0 0 1 1 *` | at midnight on the 1st of January |
| `@monthly` | `0 0 1 * *` | at midnight on the 1st of every month |
| `@weekly` | `0 0 * * 0` | at midnight every Sunday |
| `@daily`, `@midnight` | `0 0 * * *` | at midnight every day |
| `@hourly` | `0 * * * *` | at the start of every hour |

### Examples

| Expression | Runs |
|---|---|
| `* * * * *` | every minute |
| `*/15 * * * *` | every 15 minutes: at :00, :15, :30 and :45 |
| `5-59/15 * * * *` | every 15 minutes from :05: at :05, :20, :35 and :50 |
| `0 * * * *` | every hour, on the hour |
| `0 */6 * * *` | every 6 hours: at 00:00, 06:00, 12:00 and 18:00 |
| `30 9 * * *` | every day at 09:30 |
| `0 9 * * MON-FRI` | at 09:00, Monday to Friday |
| `*/30 9-17 * * MON-FRI` | every 30 minutes from 09:00 to 17:30, Monday to Friday |
| `0 22-23,0-2 * * *` | every hour from 22:00 to 02:00 |
| `0 0 * * SAT,SUN` | at midnight on Saturdays and Sundays |
| `0 12 1,15 * *` | at noon on the 1st and the 15th of every month |
| `0 0 1 1,4,7,10 *` | at midnight on the first day of every quarter |

### Not supported

CronCalc rejects syntax that cron does not have, or that cannot be calculated:

| Syntax | Example | Instead |
|---|---|---|
| seconds and years: 6 or 7 fields | `0 30 9 * * *` | five fields: `30 9 * * *` |
| `L`, `W`, `#` and `?` (Quartz) | `0 0 L * *` | filter the runs, as in [these examples](#filtering-the-runs) |
| random values `~` (cronie) | `0 ~ * * *` | a fixed time |
| `@reboot` | `@reboot` | none: it runs when cron starts, so it has no schedule |
| a step after a single value | `5/15 * * * *` | a step over a range: `5-59/15 * * * *` |
| a reversed range | `0 22-2 * * *` | two ranges: `0 22-23,0-2 * * *` |

## How cron runs jobs

CronCalc follows cron's own rules, so its results match what cron does.

### Day of month and day of week

When **both** day fields are restricted, cron runs a job on the days that match **either** of them. This often surprises:

| Expression | You might expect | Cron runs it in January 2025 on |
|---|---|---|
| `0 0 13 * FRI` | Friday the 13th (there is none in January) | 3, 10, 13, 17, 24, 31: every Friday, and the 13th |
| `0 0 1-7 * MON` | the first Monday of the month, the 6th | 1 to 7, 13, 20, 27: the first 7 days, and every Monday |

`0 0 13 * FRI` in January 2025, with the days on which it runs marked:

| Mon | Tue | Wed | Thu | Fri | Sat | Sun |
|:-:|:-:|:-:|:-:|:-:|:-:|:-:|
| | | 1 | 2 | **3** ● | 4 | 5 |
| 6 | 7 | 8 | 9 | **10** ● | 11 | 12 |
| **13** ● | 14 | 15 | 16 | **17** ● | 18 | 19 |
| 20 | 21 | 22 | 23 | **24** ● | 25 | 26 |
| 27 | 28 | 29 | 30 | **31** ● | | |

```ruby
CronCalc.new('0 0 13 * FRI').next(4, after: Time.new(2025, 1, 1))
# => [2025-01-03 00:00:00 +0100, 2025-01-10 00:00:00 +0100, 2025-01-13 00:00:00 +0100, 2025-01-17 00:00:00 +0100]
```

When one of the day fields starts with `*`, a day must match **both**, so the other field decides:

| Expression | Cron runs it in January 2025 on |
|---|---|
| `0 0 13 * *` | 13 |
| `0 0 * * FRI` | 3, 10, 17, 24, 31 |
| `0 0 */2 * FRI` | 3, 17, 31: Fridays on odd days, as `*/2` starts with `*` |

As in cron, what counts is whether a field **starts** with `*`, not which days it allows: `0 0 1-31 * FRI` runs every day, because neither field starts with `*` and every day matches `1-31`.

#### Filtering the runs

Cron cannot express "Friday the 13th", "the first Monday of the month" or "the last day of the month". To find such days, match one field and filter the runs in Ruby:

```ruby
# Friday the 13th
CronCalc.new('0 0 13 * *').in(Date.new(2025, 1, 1)..Date.new(2026, 12, 31)).select(&:friday?)
# => [2025-06-13 00:00:00 +0200, 2026-02-13 00:00:00 +0100, 2026-03-13 00:00:00 +0100, 2026-11-13 00:00:00 +0100]

first_quarter = Date.new(2025, 1, 1)..Date.new(2025, 3, 31)

# The first Monday of the month
CronCalc.new('0 9 1-7 * *').in(first_quarter).select(&:monday?)
# => [2025-01-06 09:00:00 +0100, 2025-02-03 09:00:00 +0100, 2025-03-03 09:00:00 +0100]

# The last day of the month
CronCalc.new('0 0 28-31 * *').in(first_quarter).select { |time| time.to_date.next_day.day == 1 }
# => [2025-01-31 00:00:00 +0100, 2025-02-28 00:00:00 +0100, 2025-03-31 00:00:00 +0200]
```

### Daylight saving time

When the clock changes, cron runs jobs this way:

| Job | The clock skips forward (02:00 → 03:00) | The clock goes back (03:00 → 02:00) |
|---|---|---|
| at a fixed time, e.g. `30 2 * * *` | runs once, right after the change | runs once, the first time |
| with a minute or hour field that starts with `*`, e.g. `30 * * * *` | skips the missing times | runs again in the repeated hour |

**30 March 2025 in Warsaw:** at 02:00, the clock skips to 03:00.

| Clock | 01:30 | 02:30 | 03:00 | 03:30 |
|---|:-:|:-:|:-:|:-:|
| UTC offset | +01:00 | *never shown* | +02:00 | +02:00 |
| `30 2 * * *` | | | ● | |
| `30 * * * *` | ● | | | ● |

```ruby
CronCalc.new('30 2 * * *').in(Date.new(2025, 3, 29)..Date.new(2025, 3, 31))
# => [2025-03-29 02:30:00 +0100, 2025-03-30 03:00:00 +0200, 2025-03-31 02:30:00 +0200]

CronCalc.new('30 * * * *').in(Time.utc(2025, 3, 30, 0)..Time.utc(2025, 3, 30, 1, 30))
# => [2025-03-30 01:30:00 +0100, 2025-03-30 03:30:00 +0200]
```

**26 October 2025 in Warsaw:** at 03:00, the clock goes back to 02:00.

| Clock | 01:30 | 02:30 | 02:30 again | 03:30 |
|---|:-:|:-:|:-:|:-:|
| UTC offset | +02:00 | +02:00 | +01:00 | +01:00 |
| `30 2 * * *` | | ● | | |
| `30 * * * *` | ● | ● | ● | ● |

```ruby
CronCalc.new('30 2 * * *').in(Date.new(2025, 10, 26)..Date.new(2025, 10, 26))
# => [2025-10-26 02:30:00 +0200]

CronCalc.new('30 * * * *').in(Time.utc(2025, 10, 26, 0)..Time.utc(2025, 10, 26, 1, 30))
# => [2025-10-26 02:30:00 +0200, 2025-10-26 02:30:00 +0100]
```

> [!NOTE]
> The same rules apply to any change of the clock: changes of 30 minutes (Lord Howe Island), changes at midnight (Chile), and even a day skipped entirely (Samoa, 2011). Cron itself, though, takes a change of more than 3 hours for a correction of the clock and just goes on from the new time, so it would not run the jobs of the skipped day.

## Time zones

CronCalc calculates in the time zone of the machine it runs on, the system time zone, just like cron: `0 9 * * *` means 09:00 on the clock of the machine, and the runs are `Time` objects in that zone. If cron on the same machine runs your jobs, that is exactly the zone you need.

> [!TIP]
> `Time.now.zone` shows the system time zone, for example `"CET"`. Servers and containers often run in UTC.

The system time zone is the one that the `TZ` environment variable sets, or else the operating system. To calculate in another zone, change `TZ`:

| You want to | Do this |
|---|---|
| calculate as cron on this machine runs jobs | nothing, this is the default |
| calculate in another zone, in the whole program | [start the program with `TZ`](#in-the-whole-program) |
| calculate in another zone, in a block of code | [change `ENV['TZ']` around the block](#in-a-block-of-code) |
| show the runs in another zone | convert them: `time.getlocal('+09:00')`, or `time.in_time_zone('Tokyo')` in Rails |

### In the whole program

```sh
TZ=America/New_York ruby schedule.rb
TZ=Asia/Tokyo bin/rails console
```

### In a block of code

Ruby follows changes of `ENV['TZ']` while it runs, so a small helper can change the zone for a block of code:

```ruby
def with_time_zone(zone)
  previous = ENV['TZ']
  ENV['TZ'] = zone
  yield
ensure
  ENV['TZ'] = previous
end

with_time_zone('America/New_York') do
  CronCalc.new('0 9 * * *').next(after: Time.utc(2025, 1, 1))
end
# => 2025-01-01 09:00:00 -0500
```

The runs keep the zone in which they were calculated, also after the block.

> [!WARNING]
> `ENV['TZ']` belongs to the whole process: while the block runs, every thread sees the other zone, for example in `Time.now` and `Time.local`. Use such a block in scripts, rake tasks, the console and tests. In a web server or a job worker with several threads, start the process with `TZ` instead.

### In Rails

Rails has a time zone of its own, `config.time_zone`, which `Time.zone`, `Time.current` and Active Record use. It is not the system time zone, so it does not change how CronCalc calculates, and neither does `Time.use_zone`:

```ruby
Time.use_zone('Tokyo') do
  CronCalc.new('0 9 * * *').next(after: Time.utc(2025, 1, 1))
end
# => 2025-01-01 09:00:00 +0100
```

That is 09:00 in the system time zone (here `Europe/Warsaw`), not in Tokyo. So in Rails:

- to **show** the runs in the zone of the app, convert them: `cron.next.in_time_zone`;
- to **calculate** in the zone of the app, start the app with that zone in `TZ`, or use the [block above](#in-a-block-of-code) with `Time.zone.tzinfo.name`, the name of the zone (such as `"Europe/Warsaw"`), keeping the warning about threads in mind.

## Upgrading from 1.x

Version 2.0 keeps the cron syntax and the `in`, `next` and `last` methods, with these changes:

| | 1.x | 2.0 |
|---|---|---|
| Ruby | 2.6 or newer | 3.2 or newer |
| `next` and `last` without a count | an `Array` with one `Time` | a `Time`, or `nil` |
| A run at exactly `after:` or `before:` | included | excluded |
| `max_years:` | how far `next` and `last` look (5 years by default) | removed: they look as far as needed |
| Both day fields restricted, e.g. `0 0 13 * FRI` | days that match both (Friday the 13th) | days that match either, as in cron (Fridays and 13ths) |
| Daylight saving time | as Ruby normalizes local times | as cron runs jobs |
| The message of `CronCalc::Error` (a `RuntimeError` in both) | always `Cron expression is not supported or invalid` | what is invalid |
| Reversed ranges, e.g. `10-5` | accepted, matched nothing | rejected |
| Ranges ending on Sunday, e.g. `FRI-SUN` | accepted, matched nothing | Friday to Sunday |
| `cron_string` | the expression with `@daily` and the like expanded | the expression as given |
| `cron_parts`, `RANGE`, `WDAYS`, `MONTHS` | public | removed |

In code:

| 1.x | 2.0 |
|---|---|
| `cron.next.first`, `cron.last.first` | `cron.next`, `cron.last` |
| `cron.next`, an `Array` | `cron.next(1)` |
| `cron.next(5, max_years: 10)` | `cron.next(5)` |
| `CronCalc.new('0 0 13 * FRI')` for Friday the 13th | `CronCalc.new('0 0 13 * *')`, and [filter the runs](#filtering-the-runs) with `select(&:friday?)` |

New in 2.0:
- `match?` and `CronCalc.valid?`;
- date ranges in `in`;
- more syntax: `7` for Sunday, names in any case, steps over ranges (`0-30/10`), ranges ending on Sunday (`FRI-SUN`), and several spaces or tabs between fields.

## Development

After checking out the repository:

```sh
bundle install
bundle exec rake   # the tests (with and without ActiveSupport), RuboCop and the RBS signatures in sig/
```

## Contributing

Bug reports and pull requests are welcome on GitHub at https://github.com/mizinsky/cron_calc.

You can also read the [article about CronCalc](https://medium.com/@mizinsky/calculate-your-cron-occurrences-with-ease-adf4219933fa), written for version 1.

## License

The gem is available as open source under the terms of the [MIT License](https://opensource.org/licenses/MIT).
