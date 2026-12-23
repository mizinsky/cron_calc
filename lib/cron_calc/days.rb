# frozen_string_literal: true

module CronCalc
  # The days on which a job runs, given by the day of month, month and day of week fields.
  class Days
    # A whole cycle of the Gregorian calendar: fields that match no day in this many
    # years in a row, such as "30 2 *", never match.
    MAX_YEARS_WITHOUT_DAYS = 400

    def initialize(day, month, wday)
      @day = day
      @month = month
      @wday = wday
      # As in cron: when either day field starts with "*", a day must match both of them,
      # otherwise it must match one of them.
      @both = day.star? || wday.star?
      freeze
    end

    def include?(date) = @month.include?(date.month) && day?(date.day, date.wday)

    # Yields the matching days in order, starting with the date, until no day matches for 400 years.
    def each(from, forward:, &)
      limit = MAX_YEARS_WITHOUT_DAYS * @month.values.size
      months_without_days = 0
      each_month(from, forward) do |year, month|
        dates = from_date(in_month(year, month), from, forward)
        months_without_days = dates.empty? ? months_without_days + 1 : 0
        break if months_without_days > limit

        dates.each(&)
      end
    end

    private

    def day?(day, wday)
      day = @day.include?(day)
      wday = @wday.include?(wday)
      @both ? day && wday : day || wday
    end

    # Yields the years and months of the month field in order, starting with the month of the date.
    def each_month(from, forward)
      months = forward ? @month.values : @month.values.reverse
      from.year.step(by: forward ? 1 : -1) do |year|
        months.each do |month|
          yield year, month unless year == from.year && (forward ? month < from.month : month > from.month)
        end
      end
    end

    # The matching days of the month, in order. When both day fields must match,
    # only the days of the day of month field are checked.
    def in_month(year, month)
      first = Date.new(year, month, 1, Date::GREGORIAN)
      length = Date.new(year, month, -1, Date::GREGORIAN).day
      wday = first.wday
      (@both ? @day.values : 1..length).filter_map do |day|
        first + (day - 1) if day <= length && day?(day, (wday + day - 1) % 7)
      end
    end

    # The dates from the date `from` on, or (backward) up to it, the latest first.
    def from_date(dates, from, forward)
      forward ? dates.drop_while { |date| date < from } : dates.reverse.drop_while { |date| date > from }
    end
  end
end
