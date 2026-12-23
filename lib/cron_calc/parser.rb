# frozen_string_literal: true

module CronCalc
  # A cron expression, which calculates when its job runs. Create one with CronCalc.new.
  #
  # Occurrences are calculated as cron (Vixie cron and cronie) runs jobs:
  # - When both day fields are restricted, a day matches if either of them matches.
  #   When one of them starts with "*", a day must match both.
  # - When the clock skips forward (DST), a job set for a skipped time runs once at
  #   the first time after the change, unless its minute or hour field starts with "*".
  # - When the clock goes back, a job runs again in the repeated hour only if its minute
  #   or hour field starts with "*".
  class Parser
    attr_reader :cron_string, :time_zone

    # @param cron_string [String] five fields, such as "*/15 9-17 * * MON-FRI", or "@daily" etc.
    # @param time_zone [nil, String, Object] the zone of the expression and of the results:
    #   nil for the system time zone, a UTC offset ("+09:00", "UTC"), a zone name
    #   ("Europe/Warsaw", needs the tzinfo gem) or a TZInfo::Timezone or ActiveSupport::TimeZone
    # @raise [CronCalc::Error] if the expression or the time zone is invalid
    def initialize(cron_string, time_zone: nil)
      minute, hour, *days = Field.parse_expression(cron_string)
      @cron_string = -cron_string
      @time_zone = time_zone
      @zone = Zone.new(time_zone)
      @times_of_day = times_of_day(hour, minute)
      @wildcard = minute.star? || hour.star?
      @days = Days.new(*days)
      freeze
    end

    # All occurrences in the period, in order.
    # @param period [Range<Time>, Range<Date>] an inclusive (a..b) or exclusive (a...b) range. A Date
    #   stands for the start of the day in the time zone of the expression; an inclusive Date end
    #   includes the whole day, so Date.new(2025, 1, 1)..Date.new(2025, 1, 31) covers January.
    # @return [Array<Time>]
    def in(period)
      from, to = bounds(period)
      each_instant(from, forward: true).with_object([]) do |instant, occurrences|
        break occurrences if instant >= to

        occurrences << @zone.time_at(instant)
      end
    end

    # The next occurrence, or the next `count` occurrences, strictly after the time.
    # @return [Time, nil] without count: the occurrence, or nil if there is none
    # @return [Array<Time>] with count
    def next(count = nil, after: Time.now) = first_of(each(after:), count)

    # The last occurrence, or the last `count` occurrences, strictly before the time.
    # @return [Time, nil] without count: the occurrence, or nil if there is none
    # @return [Array<Time>] with count, the latest first
    def last(count = nil, before: Time.now) = first_of(reverse_each(before:), count)

    # Yields every occurrence strictly after the time, in order, without an end.
    # Without a block, returns an Enumerator, e.g. cron.each.lazy.select(&:friday?).first(10).
    def each(after: Time.now)
      return enum_for(__method__, after:) unless block_given?

      each_instant(instant(after).floor + 1, forward: true) { |instant| yield @zone.time_at(instant) }
      self
    end

    # Yields every occurrence strictly before the time, the latest first, without an end.
    # Without a block, returns an Enumerator.
    def reverse_each(before: Time.now)
      return enum_for(__method__, before:) unless block_given?

      each_instant(instant(before).ceil - 1, forward: false) { |instant| yield @zone.time_at(instant) }
      self
    end

    # Whether the job runs in the minute of the time (seconds are ignored).
    def match?(time)
      minute = @zone.minute_of(instant(time))
      date = @zone.date_of(minute)
      # A change of the clock can move an occurrence to the next day.
      instants_on(date).include?(minute) || instants_on(date - 1).include?(minute)
    end

    def to_s = cron_string

    def inspect
      zone = " time_zone: #{@zone.name.inspect}" if time_zone
      "#<#{self.class} #{cron_string.inspect}#{zone}>"
    end

    private

    # The times of day of the occurrences, as seconds after midnight, in order.
    def times_of_day(hour, minute)
      seconds = minute.values.map { |value| value * 60 }
      hour.values.flat_map { |value| seconds.map { |second| (value * 3600) + second } }.freeze
    end

    def first_of(occurrences, count) = count.nil? ? occurrences.first : occurrences.first(count)

    # The period as Integer instants: from the first that may be an occurrence to the first that may not.
    def bounds(period)
      first = period.begin
      last = period.end
      raise ArgumentError, "period must have a beginning and an end, got #{period.inspect}" unless first && last

      from = instant(first).ceil
      return [from, instant(last).ceil] if period.exclude_end?
      return [from, instant(last + 1)] if last.instance_of?(Date) # the whole day

      [from, instant(last).floor + 1]
    end

    # Seconds since the epoch, as a Rational. A Date stands for the start of the day.
    def instant(time)
      return time.to_r if time.is_a?(Time) # also ActiveSupport::TimeWithZone
      return @zone.start_of(time.gregorian) if time.instance_of?(Date)
      return time.to_time.to_r if time.respond_to?(:to_time)

      raise ArgumentError, "expected a Time, got #{time.inspect}"
    end

    # Yields the instants of the occurrences in order, from the Integer instant `start` on
    # (backward: up to it). It looks from the day before the date of `start` (backward: the day
    # after it), since a change of the clock can move an occurrence to the next day.
    def each_instant(start, forward:)
      return enum_for(__method__, start, forward:) unless block_given?

      direction = forward ? 1 : -1
      previous = nil
      each_batch(@zone.date_of(start) - direction, forward:) do |instants|
        from_start(instants, start, forward).each do |current|
          next if previous && (current <=> previous) != direction # already yielded

          yield previous = current
        end
      end
    end

    # The sorted instants from the start on, or (backward) up to the start, the latest first.
    def from_start(instants, start, forward)
      if forward
        instants[(instants.bsearch_index { |instant| instant >= start } || instants.size)..]
      else
        instants[0, instants.bsearch_index { |instant| instant > start } || instants.size].reverse
      end
    end

    # Yields the instants of the matching days, a day at a time, each day sorted. The instants
    # of days around a change of the clock can interleave, so they are merged with the next day's.
    def each_batch(from, forward:)
      pending = nil
      @days.each(from, forward:) do |date|
        instants, steady = @zone.instants_on(date, @times_of_day, wildcard: @wildcard)
        instants = (pending + instants).sort if pending
        pending = steady ? nil : instants
        yield instants if steady
      end
      yield pending if pending
    end

    # The instants of the occurrences on the date, in order.
    def instants_on(date)
      return [] unless @days.include?(date)

      @zone.instants_on(date, @times_of_day, wildcard: @wildcard).first
    end
  end
end
