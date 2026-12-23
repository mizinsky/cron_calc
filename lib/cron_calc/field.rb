# frozen_string_literal: true

module CronCalc
  # One field of a cron expression, such as "*/15" in "*/15 9-17 * * MON-FRI".
  # It knows the values it allows and whether it starts with "*", which cron
  # uses to combine the two day fields and to handle changes of the clock.
  class Field
    RANGES = { minute: 0..59, hour: 0..23, day: 1..31, month: 1..12, wday: 0..7 }.freeze

    NAMES = {
      month: %w[jan feb mar apr may jun jul aug sep oct nov dec].zip(1..12).to_h.freeze,
      wday: %w[sun mon tue wed thu fri sat].zip(0..6).to_h.freeze
    }.freeze

    LABELS = { minute: 'minute', hour: 'hour', day: 'day of month', month: 'month', wday: 'day of week' }.freeze

    attr_reader :values

    # The five fields of a cron expression, or of a predefined definition such as "@daily".
    # @raise [CronCalc::Error] if the expression is invalid
    def self.parse_expression(cron_string)
      texts = split(cron_string)
      raise Error, "expected 5 fields, got #{texts.size}" unless texts.size == RANGES.size

      RANGES.keys.zip(texts).map { |unit, text| parse(text, unit) }
    rescue Error => e
      raise Error, "Invalid cron expression #{cron_string.inspect}: #{e.message}"
    end

    # The fields of the expression as text, with a predefined definition expanded.
    def self.split(cron_string)
      raise Error, 'expected a String' unless cron_string.is_a?(String)

      encoding = cron_string.encoding
      raise Error, "invalid byte sequence in #{encoding}" unless cron_string.valid_encoding?
      raise Error, "incompatible encoding #{encoding}" unless encoding.ascii_compatible?

      string = cron_string.strip
      return string.split(/[ \t]+/) unless string.start_with?('@') # cron separates fields by spaces and tabs only
      raise Error, '@reboot runs when cron starts, so it has no schedule' if string == '@reboot'

      PREDEFINED_DEFINITIONS.fetch(string) { raise Error, "unknown definition #{string}" }.split
    end

    # @param text [String] the field, e.g. "1,15-20" or "MON-FRI/2"
    # @param unit [Symbol] one of :minute, :hour, :day, :month, :wday
    # @raise [CronCalc::Error] if the field is invalid
    def self.parse(text, unit)
      values = text.split(',', -1).flat_map { |element| parse_element(element, unit) }
      values = values.map { |value| value % 7 } if unit == :wday # 7 is Sunday too
      new(values.uniq.sort, star: text.start_with?('*'))
    rescue Error => e
      raise Error, "#{e.message} in the #{LABELS.fetch(unit)} field"
    end

    def self.parse_element(element, unit)
      raise Error, 'random ranges (~) are not supported' if element.include?('~')

      range, step, *rest = element.split('/', -1)
      raise Error, "invalid element #{element.inspect}" if range.to_s.empty? || rest.any?

      from, to = range == '*' ? star_range(unit) : parse_range(range, unit)
      step ? (from..to).step(parse_step(step, range)).to_a : (from..to).to_a
    end

    # "*" covers 0-6 in the day of week field, where 7 is only another name for Sunday.
    def self.star_range(unit) = unit == :wday ? [0, 6] : RANGES.fetch(unit).minmax

    def self.parse_range(text, unit)
      first, last, *rest = text.split('-', -1)
      raise Error, "invalid range #{text.inspect}" if rest.any?

      from = parse_value(first, unit)
      to = last ? parse_value(last, unit) : from
      to = 7 if unit == :wday && to.zero? && from.positive? # e.g. FRI-SUN
      raise Error, "range #{text} is reversed" if from > to

      [from, to]
    end

    def self.parse_value(token, unit)
      range = RANGES.fetch(unit)
      value = token.match?(/\A\d+\z/) ? Integer(token, 10) : NAMES.dig(unit, token.downcase)
      raise Error, "invalid value #{token.inspect}" unless value
      raise Error, "#{value} is out of range #{range.min}-#{range.max}" unless range.cover?(value)

      value
    end

    def self.parse_step(text, range)
      unless range == '*' || range.include?('-')
        raise Error, "a step needs * or a range before it, e.g. */15 or 0-30/15, not #{range}/#{text}"
      end
      raise Error, "step #{text.inspect} must be a positive number" unless text.match?(/\A\d+\z/) && text.to_i.positive?

      text.to_i
    end

    private_class_method :new, :split, :parse_element, :star_range, :parse_range, :parse_value, :parse_step

    def initialize(values, star:)
      @values = values.freeze
      @mask = values.sum { |value| 1 << value }
      @star = star
      freeze
    end

    def include?(value) = @mask[value] == 1

    # Whether the field starts with "*", e.g. "*" or "*/15".
    def star? = @star
  end
end
