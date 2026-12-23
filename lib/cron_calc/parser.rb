# frozen_string_literal: true

module CronCalc
  # A cron expression, which calculates when its job runs. Create one with CronCalc.new.
  #
  # Occurrences are calculated as cron (Vixie cron and cronie) runs jobs, in the system time zone:
  # - When both day fields are restricted, a day matches if either of them matches.
  #   When one of them starts with "*", a day must match both.
  # - When the clock skips forward (DST), a job set for a skipped time runs once at
  #   the first time after the change, unless its minute or hour field starts with "*".
  # - When the clock goes back, a job runs again in the repeated hour only if its minute
  #   or hour field starts with "*".
  class Parser
    attr_reader :cron_string

    # @param cron_string [String] five fields, such as "*/15 9-17 * * MON-FRI", or "@daily" etc.
    # @raise [CronCalc::Error] if the expression is invalid
    def initialize(cron_string)
      minute, hour, *days = Field.parse_expression(cron_string)
      @cron_string = -cron_string
      @times_of_day = times_of_day(hour, minute)
      @wildcard = minute.star? || hour.star?
      @days = Days.new(*days)
      freeze
    end

    # All occurrences in the period, in order.
    # @param period [Range<Time>, Range<Date>] an inclusive (a..b) or exclusive (a...b) range. A Date
    #   stands for the start of the day in the system time zone; an inclusive Date end includes
    #   the whole day, so Date.new(2025, 1, 1)..Date.new(2025, 1, 31) covers January.
    # @return [Array<Time>]
    def in(period)
      from, to = bounds(period)
      each_instant(from, forward: true).with_object([]) do |instant, occurrences|
        break occurrences if instant >= to

        occurrences << time_at(instant)
      end
    end

    # The next occurrence, or the next `count` occurrences, strictly after the time.
    # @return [Time, nil] without count: the occurrence, or nil if there is none
    # @return [Array<Time>] with count
    def next(count = nil, after: Time.now) = first_of(instant(after).floor + 1, count, forward: true)

    # The last occurrence, or the last `count` occurrences, strictly before the time.
    # @return [Time, nil] without count: the occurrence, or nil if there is none
    # @return [Array<Time>] with count, the latest first
    def last(count = nil, before: Time.now) = first_of(instant(before).ceil - 1, count, forward: false)

    # Whether the job runs in the minute of the time (seconds are ignored).
    def match?(time)
      minute = Zone.minute_of(instant(time))
      date = Zone.date_of(minute)
      # A change of the clock can move an occurrence to the next day.
      instants_on(date).include?(minute) || instants_on(date - 1).include?(minute)
    end

    def to_s = cron_string

    def inspect = "#<#{self.class} #{cron_string.inspect}>"

    private

    # The times of day of the occurrences, as seconds after midnight, in order.
    def times_of_day(hour, minute)
      seconds = minute.values.map { |value| value * 60 }
      hour.values.flat_map { |value| seconds.map { |second| (value * 3600) + second } }.freeze
    end

    # The first occurrence from the Integer instant `start` on (backward: up to it), or the first `count` of them.
    def first_of(start, count, forward:)
      instants = each_instant(start, forward:)
      return instants.first(count).map { |instant| time_at(instant) } unless count.nil?

      instant = instants.first
      time_at(instant) if instant
    end

    # The instant as a Time in the system time zone. Ruby reads the wall clock of a Time only when it
    # is first needed, so it is read now: the Time keeps this zone even if ENV['TZ'] changes later.
    def time_at(instant) = Time.at(instant).localtime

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
      return Zone.start_of(time.gregorian) if time.instance_of?(Date)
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
      each_batch(Zone.date_of(start) - direction, forward:) do |instants|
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
        instants, steady = Zone.instants_on(date, @times_of_day, wildcard: @wildcard)
        instants = (pending + instants).sort if pending
        pending = steady ? nil : instants
        yield instants if steady
      end
      yield pending if pending
    end

    # The instants of the occurrences on the date, in order.
    def instants_on(date)
      return [] unless @days.include?(date)

      Zone.instants_on(date, @times_of_day, wildcard: @wildcard).first
    end
  end
end
