# frozen_string_literal: true

module CronCalc
  # The system time zone, in which cron runs jobs: the zone of Time.now, given by the TZ
  # environment variable or by the system. Converts between instants (Integer seconds since
  # the epoch) and its wall clock, and applies cron's rules when the clock changes.
  module Zone
    # UTC offsets are within 16 hours of UTC (between -12:00 and +14:00 today, up to 15:56 in the
    # 19th century), so the wall clock shows a day only from 16 hours before its midnight
    # (read as if it were UTC) to 40 hours after it.
    EARLIEST = 16 * 3600
    LATEST = 40 * 3600
    DAY = 24 * 3600
    EPOCH = Date.new(1970, 1, 1).jd

    # The date that the wall clock shows at the instant.
    def self.date_of(instant)
      time = Time.at(instant)
      Date.new(time.year, time.month, time.day, Date::GREGORIAN)
    end

    # The instant at which the minute of the wall clock that contains the instant starts.
    def self.minute_of(instant)
      instant = instant.floor
      instant - Time.at(instant).sec
    end

    # The first instant of the date: its midnight, or the end of the change if the clock skips midnight.
    def self.start_of(date)
      instants, = instants_on(date, [0], wildcard: false)
      instants.first
    end

    # The instants at which a job runs on the date at the times of day (seconds after midnight), in order,
    # and whether the UTC offset stays the same around the date. When it changes, cron's rules apply:
    # - a time that the clock skips runs once, right after the change, unless the job is a wildcard job;
    # - a time that the clock repeats runs once, or every time it is shown if the job is a wildcard job.
    # @param wildcard [Boolean] whether the minute or hour field of the job starts with "*"
    def self.instants_on(date, times, wildcard:)
      midnight = (date.jd - EPOCH) * DAY # the wall clock at midnight, read as if it were UTC
      before = offset_at(midnight - EARLIEST)
      after = offset_at(midnight + LATEST)
      return [times.map { |time| midnight + time - before }, true] if before == after

      [times.flat_map { |time| instants_at(midnight + time, before, after, wildcard) }.uniq.sort, false]
    end

    # The UTC offset, in seconds, at the instant.
    def self.offset_at(instant) = Time.at(instant).utc_offset

    # The instants at which a job set for the wall clock time `wall` runs, on a day when the offset changes.
    def self.instants_at(wall, before, after, wildcard)
      instants = [wall - before, wall - after].select { |instant| instant + offset_at(instant) == wall }
      return wildcard ? instants.sort : [instants.min] if instants.any?

      # The clock skips the time, so the offset grows from `before` to `after`.
      wildcard ? [] : [transition(wall - after, wall - before)]
    end

    # The first instant with the new UTC offset, when the offset changes after the instant
    # `old` (which has the old offset) and at or before the instant `new`.
    def self.transition(old, new)
      new_offset = offset_at(new)
      while new - old > 1
        middle = (old + new) / 2
        offset_at(middle) == new_offset ? new = middle : old = middle
      end
      new
    end

    private_class_method :offset_at, :instants_at, :transition
  end
end
