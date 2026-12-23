# frozen_string_literal: true

module CronCalc
  # The time zone in which a cron expression is read. Converts between instants
  # (Integer seconds since the epoch) and the wall clock of the zone.
  #
  # Accepts nil (the system time zone), a UTC offset such as "+09:00" or "UTC",
  # a zone name such as "Europe/Warsaw" (needs the tzinfo gem), or a zone object:
  # TZInfo::Timezone, ActiveSupport::TimeZone or any object that Time accepts as a zone.
  class Zone
    # UTC offsets are within 16 hours of UTC (between -12:00 and +14:00 today, up to 15:56 in the
    # 19th century), so the wall clock shows a day only from 16 hours before its midnight
    # (read as if it were UTC) to 40 hours after it.
    EARLIEST = 16 * 3600
    LATEST = 40 * 3600
    DAY = 24 * 3600
    EPOCH = Date.new(1970, 1, 1).jd

    def initialize(time_zone)
      @zone = resolve(time_zone)
      @fixed_offset = Time.at(0, in: @zone).utc_offset if @zone.is_a?(String)
      freeze
    end

    # The name of the zone, such as "Europe/Warsaw" or "+09:00", or nil for the system time zone.
    def name = @zone.respond_to?(:identifier) ? @zone.identifier : @zone&.to_s

    def time_at(instant) = @zone ? Time.at(instant, in: @zone) : Time.at(instant)

    # The UTC offset, in seconds, at the instant.
    def offset_at(instant) = @fixed_offset || time_at(instant).utc_offset

    # The date that the wall clock shows at the instant.
    def date_of(instant)
      time = time_at(instant)
      Date.new(time.year, time.month, time.day, Date::GREGORIAN)
    end

    # The instant at which the minute of the wall clock that contains the instant starts.
    def minute_of(instant)
      instant = instant.floor
      instant - time_at(instant).sec
    end

    # The first instant of the date: its midnight, or the end of the change if the clock skips midnight.
    def start_of(date)
      instants, = instants_on(date, [0], wildcard: false)
      instants.first
    end

    # The instants at which a job runs on the date at the times of day (seconds after midnight), in order,
    # and whether the UTC offset stays the same around the date. When it changes, cron's rules apply:
    # - a time that the clock skips runs once, right after the change, unless the job is a wildcard job;
    # - a time that the clock repeats runs once, or every time it is shown if the job is a wildcard job.
    # @param wildcard [Boolean] whether the minute or hour field of the job starts with "*"
    def instants_on(date, times, wildcard:)
      midnight = (date.jd - EPOCH) * DAY # the wall clock at midnight, read as if it were UTC
      before = offset_at(midnight - EARLIEST)
      after = offset_at(midnight + LATEST)
      return [times.map { |time| midnight + time - before }, true] if before == after

      [times.flat_map { |time| instants_at(midnight + time, before, after, wildcard) }.uniq.sort, false]
    end

    private

    # The instants at which a job set for the wall clock time `wall` runs, on a day when the offset changes.
    def instants_at(wall, before, after, wildcard)
      instants = [wall - before, wall - after].select { |instant| instant + offset_at(instant) == wall }
      return wildcard ? instants.sort : [instants.min] if instants.any?

      # The clock skips the time, so the offset grows from `before` to `after`.
      wildcard ? [] : [transition(wall - after, wall - before)]
    end

    # The first instant with the new UTC offset, when the offset changes after the instant
    # `old` (which has the old offset) and at or before the instant `new`.
    def transition(old, new)
      new_offset = offset_at(new)
      while new - old > 1
        middle = (old + new) / 2
        offset_at(middle) == new_offset ? new = middle : old = middle
      end
      new
    end

    def resolve(time_zone)
      case time_zone
      when nil then nil
      when String then offset?(time_zone) ? time_zone : named(time_zone)
      else
        zone = time_zone.respond_to?(:tzinfo) ? time_zone.tzinfo : time_zone # ActiveSupport::TimeZone
        return zone if zone.respond_to?(:utc_to_local)

        raise Error, "Unsupported time zone #{time_zone.inspect}"
      end
    end

    def offset?(string)
      Time.at(0, in: string)
      true
    rescue ArgumentError
      false
    end

    def named(name)
      require 'tzinfo'
      TZInfo::Timezone.get(name)
    rescue LoadError
      raise Error, "Time zone names such as #{name.inspect} need the tzinfo gem"
    rescue TZInfo::InvalidTimezoneIdentifier
      raise Error, "Unknown time zone #{name.inspect}"
    end
  end
end
