# frozen_string_literal: true

require_relative 'cron_calc/version'
require 'time'

# The CronCalc is gem-wrapper module for the Parser class
module CronCalc
  # Raised for an invalid or unsupported cron expression. It is a RuntimeError,
  # which is what versions before 1.1 raised, so existing rescue clauses still work.
  class Error < RuntimeError; end

  RANGE = {
    minutes: 0..59,
    hours: 0..23,
    days: 1..31,
    months: 1..12,
    wdays: 0..6
  }.freeze

  WDAYS = {
    'SUN' => '0', 'MON' => '1', 'TUE' => '2', 'WED' => '3',
    'THU' => '4', 'FRI' => '5', 'SAT' => '6'
  }.freeze

  MONTHS = {
    'JAN' => '1', 'FEB' => '2', 'MAR' => '3', 'APR' => '4',
    'MAY' => '5', 'JUN' => '6', 'JUL' => '7', 'AUG' => '8',
    'SEP' => '9', 'OCT' => '10', 'NOV' => '11', 'DEC' => '12'
  }.freeze

  PREDEFINED_DEFINITIONS = {
    '@yearly' => '0 0 1 1 *', '@annually' => '0 0 1 1 *',
    '@monthly' => '0 0 1 * *',
    '@weekly' => '0 0 * * 0',
    '@daily' => '0 0 * * *', '@midnight' => '0 0 * * *',
    '@hourly' => '0 * * * *'
  }.freeze

  def self.new(cron_string)
    Parser.new(cron_string)
  end

  # The Parser class provides functionality to parse and calculate occurrences
  # of cron jobs within a given time period. It interprets cron strings and
  # calculates when cron jobs will occur
  class Parser
    NAMES = { months: MONTHS, wdays: WDAYS }.freeze
    private_constant :NAMES

    # cron_parts holds the fields of the cron expression, with month and weekday names replaced by numbers.
    attr_reader :cron_string, :cron_parts

    # @param cron_string [String] A five-field cron expression or a predefined definition such as '@daily'.
    # @raise [CronCalc::Error] If the expression is invalid or not supported.
    def initialize(cron_string)
      @cron_string = PREDEFINED_DEFINITIONS.fetch(cron_string, cron_string)
      fields = @cron_string.split(/ /, -1) if @cron_string.is_a?(String)
      invalid! unless fields&.size == RANGE.size && !fields.include?('')

      # The allowed values of each field, e.g. { minutes: [0, 30], hours: [9], ... }
      @values = RANGE.keys.zip(fields).to_h { |unit, field| [unit, parse_field(field, unit)] }
      @cron_parts = split_cron_string
    end

    # Calculates cron job occurrences within a given time period.
    # @param period [Range] The time period for which to calculate cron job occurrences.
    #   Both an inclusive (a..b) and an exclusive (a...b) end are supported.
    # @return [Array<Time>] An array of Time instances representing each occurrence.
    def in(period)
      occurrences(period)
    end

    # Calculates the next 'n' occurrences of the cron job from a given start time.
    # @param count [Integer] The number of occurrences to calculate.
    # @param after [Time] The start time from which to calculate occurrences.
    # @param max_years [Integer] The maximum number of years to consider for the period.
    # @return [Array<Time>] An array of the next 'n' occurrences.
    def next(count = 1, after: Time.now, max_years: 5)
      occurrences(
        after..(after + (60 * 60 * 24 * 365 * max_years)),
        count
      )
    end

    # Calculates the last 'n' occurrences of the cron job until a given end time.
    # @param count [Integer] The number of past occurrences to calculate.
    # @param before [Time] The end time until which to calculate occurrences.
    # @param max_years [Integer] The maximum number of years to consider for the period.
    # @return [Array<Time>] An array of the last 'n' occurrences.
    def last(count = 1, before: Time.now, max_years: 5)
      occurrences(
        (before - (60 * 60 * 24 * 365 * max_years))..before,
        count,
        reverse: true
      )
    end

    private

    def occurrences(period, count = nil, reverse: false)
      occ = []
      return occ if count&.zero?

      each_candidate(period, reverse) do |time|
        next unless period.cover?(time)

        occ << time
        break if occ.size == count
      end
      occ
    end

    # Yields candidate times in order. Times of day are only generated for days
    # that match, so the work grows with the number of matching days and not
    # with every minute of the period.
    def each_candidate(period, reverse)
      times_of_day = ordered(@values[:hours].product(@values[:minutes]), reverse)

      each_day(period, reverse) do |day|
        times_of_day.each { |hour, minute| yield Time.new(day.year, day.month, day.day, hour, minute) }
      end
    end

    # Yields the matching days of the period in order, one year at a time.
    def each_day(period, reverse, &block)
      first = local_date(period.begin)
      last = local_date(period.end)

      ordered((first.year..last.year).to_a, reverse).each do |year|
        ordered(matching_days(year), reverse).grep(first..last).each(&block)
      end
    end

    # Occurrences are local times, so the period is compared in local time too.
    # Like Time, dates use the Gregorian calendar, also before 1582.
    def local_date(time)
      time.to_time.getlocal.to_date.gregorian
    end

    # Valid dates of the year that match the days, months and wdays fields.
    def matching_days(year)
      dates = @values[:months].product(@values[:days])
      days = dates.select { |month, day| Date.valid_date?(year, month, day, Date::GREGORIAN) }
                  .map { |month, day| Date.new(year, month, day, Date::GREGORIAN) }
      days.select { |date| @values[:wdays].include?(date.wday) }
    end

    def ordered(list, reverse)
      reverse ? list.reverse : list
    end

    # Parses one field into the sorted list of values it allows.
    # Supported forms: '*', '*/step', and a list of values or ranges such as '1,5-7'.
    def parse_field(field, unit)
      range = RANGE[unit]
      return range.to_a if field == '*'

      step = field[%r{\A\*/(\d+)\z}, 1]
      if step
        invalid! if step.to_i.zero?
        return range.step(step.to_i).to_a
      end

      field.split(',', -1).flat_map { |element| parse_element(element, unit) }.uniq.sort
    end

    # A reversed range such as '10-5' allows no values, as in versions before 1.1.
    def parse_element(element, unit)
      match = element.match(/\A(\w+)(?:-(\w+))?\z/)
      invalid! unless match

      from = parse_value(match[1], unit)
      to = match[2] ? parse_value(match[2], unit) : from
      (from..to).to_a
    end

    def parse_value(token, unit)
      token = NAMES.dig(unit, token) || token
      invalid! unless token.match?(/\A\d{1,2}\z/) && RANGE[unit].cover?(token.to_i)

      token.to_i
    end

    def split_cron_string
      splitted = cron_string.split

      {
        minutes: splitted[0],
        hours: splitted[1],
        days: splitted[2],
        months: normalize_with(splitted[3], MONTHS),
        wdays: normalize_with(splitted[4], WDAYS)
      }
    end

    def normalize_with(string, mapping)
      mapping.inject(string) { |str, (k, v)| str.gsub(k, v) }
    end

    def invalid!
      raise Error, 'Cron expression is not supported or invalid'
    end
  end
end
