# frozen_string_literal: true

RSpec.describe CronCalc::Parser do
  let(:daily) { cron('30 12 * * *') }
  let(:noon) { Time.utc(2024, 5, 10, 12, 30) }

  describe '#in' do
    it 'returns the occurrences in a period, in order' do
      expect(cron('0 */6 * * *').in(Time.utc(2024, 1, 1)..Time.utc(2024, 1, 1, 23)))
        .to eq([Time.utc(2024, 1, 1, 0), Time.utc(2024, 1, 1, 6), Time.utc(2024, 1, 1, 12), Time.utc(2024, 1, 1, 18)])
    end

    it 'includes the end of an inclusive range and excludes it from an exclusive one' do
      period_end = Time.utc(2024, 1, 2, 12, 30)
      expect(daily.in(Time.utc(2024, 1, 1, 12, 30)..period_end).size).to eq(2)
      expect(daily.in(Time.utc(2024, 1, 1, 12, 30)...period_end).size).to eq(1)
    end

    it 'includes an occurrence at the beginning' do
      expect(daily.in(noon..(noon + 60))).to eq([noon])
    end

    it 'compares bounds with fractions of a second exactly' do
      expect(daily.in((noon - 0.5)..(noon - 0.1))).to eq([])
      expect(daily.in((noon + 0.1)..(noon + 60))).to eq([])
      expect(daily.in((noon - 0.5)..(noon + 0.5))).to eq([noon])
      expect(daily.in((noon - 0.5)...(noon + 0.5))).to eq([noon])
      expect(daily.in((noon - 0.5)...noon)).to eq([])
    end

    it 'returns no occurrences for an empty or reversed period' do
      expect(daily.in(Time.utc(2024, 1, 1, 13)..Time.utc(2024, 1, 2, 12))).to eq([])
      expect(daily.in(Time.utc(2024, 1, 2)..Time.utc(2024, 1, 1))).to eq([])
    end

    it 'covers whole days for a range of dates' do
      expect(cron('0 0,23 * * *').in(Date.new(2024, 1, 1)..Date.new(2024, 1, 2)))
        .to eq([Time.utc(2024, 1, 1, 0), Time.utc(2024, 1, 1, 23), Time.utc(2024, 1, 2, 0), Time.utc(2024, 1, 2, 23)])
      expect(cron('0 0,23 * * *').in(Date.new(2024, 1, 1)...Date.new(2024, 1, 2)))
        .to eq([Time.utc(2024, 1, 1, 0), Time.utc(2024, 1, 1, 23)])
    end

    it 'reads dates in the time zone of the expression' do
      tokyo = cron('0 0 * * *', time_zone: '+09:00')
      expect(tokyo.in(Date.new(2024, 1, 1)..Date.new(2024, 1, 1))).to eq([Time.utc(2023, 12, 31, 15)])
    end

    it 'accepts a time and a date as the bounds' do
      # Plain Ruby cannot compare a Time with a Date, so these ranges use a DateTime (see active_support_spec.rb)
      expect(daily.in(DateTime.new(2024, 1, 1, 13)..Date.new(2024, 1, 2))).to eq([Time.utc(2024, 1, 2, 12, 30)])
      expect(daily.in(Date.new(2024, 1, 1)..DateTime.new(2024, 1, 1, 13))).to eq([Time.utc(2024, 1, 1, 12, 30)])
    end

    it 'accepts bounds in another time zone' do
      period = Time.new(2024, 1, 1, 14, 30, 0, '+02:00')..Time.new(2024, 1, 1, 8, 30, 0, '-04:00')
      expect(daily.in(period)).to eq([Time.utc(2024, 1, 1, 12, 30)])
    end

    it 'accepts DateTime bounds' do
      time = DateTime.new(2024, 1, 1, 12, 30)
      expect(daily.in(time..time)).to eq([Time.utc(2024, 1, 1, 12, 30)])
    end

    it 'returns every minute of a long period' do
      occurrences = cron('* * * * *').in(Date.new(2024, 1, 1)..Date.new(2024, 1, 31))
      expect(occurrences.size).to eq(31 * 24 * 60)
      expect(occurrences.each_cons(2).all? { |a, b| b - a == 60 }).to be(true)
    end

    it 'needs a period with a beginning and an end' do
      expect { daily.in(Time.utc(2024)..) }.to raise_error(ArgumentError, /period must have a beginning and an end/)
      expect { daily.in(..Time.utc(2024)) }.to raise_error(ArgumentError, /period must have a beginning and an end/)
    end

    it 'needs times or dates' do
      expect { daily.in(1..2) }.to raise_error(ArgumentError, 'expected a Time, got 1')
    end
  end

  describe '#next' do
    it 'returns the next occurrence, or nil' do
      expect(daily.next(after: Time.utc(2024, 1, 1))).to eq(Time.utc(2024, 1, 1, 12, 30))
      expect(cron('0 0 30 2 *').next(after: Time.utc(2024, 1, 1))).to be_nil
    end

    it 'returns the next occurrences with a count' do
      expect(daily.next(2, after: Time.utc(2024, 12, 31, 13)))
        .to eq([Time.utc(2025, 1, 1, 12, 30), Time.utc(2025, 1, 2, 12, 30)])
      expect(daily.next(1, after: Time.utc(2024, 1, 1))).to eq([Time.utc(2024, 1, 1, 12, 30)])
      expect(daily.next(0, after: Time.utc(2024, 1, 1))).to eq([])
      expect(cron('0 0 30 2 *').next(3, after: Time.utc(2024, 1, 1))).to eq([])
    end

    it 'returns only occurrences strictly after the time' do
      expect(daily.next(after: noon)).to eq(noon + 86_400)
      expect(daily.next(after: noon - 0.001)).to eq(noon)
    end

    it 'looks after now by default' do
      now = Time.now
      occurrence = cron('* * * * *').next
      expect(occurrence).to be > now
      expect(occurrence).to be <= Time.now + 60
    end

    it 'finds rare occurrences far ahead' do
      expect(cron('0 12 29 2 *').next(3, after: Time.utc(2024, 3, 1)))
        .to eq([Time.utc(2028, 2, 29, 12), Time.utc(2032, 2, 29, 12), Time.utc(2036, 2, 29, 12)])
      expect(cron('0 0 29 2 *').in(Date.new(2100, 1, 1)..Date.new(2103, 12, 31))).to eq([])
    end

    it 'rejects a negative count' do
      expect { daily.next(-1) }.to raise_error(ArgumentError)
    end
  end

  describe '#last' do
    it 'returns the last occurrence, or nil' do
      expect(daily.last(before: Time.utc(2024, 1, 2))).to eq(Time.utc(2024, 1, 1, 12, 30))
      expect(cron('0 0 31 4,6,9,11 *').last(before: Time.utc(2024, 1, 1))).to be_nil
    end

    it 'returns the last occurrences with a count, the latest first' do
      expect(daily.last(3, before: Time.utc(2024, 1, 2)))
        .to eq([Time.utc(2024, 1, 1, 12, 30), Time.utc(2023, 12, 31, 12, 30), Time.utc(2023, 12, 30, 12, 30)])
    end

    it 'returns only occurrences strictly before the time' do
      expect(daily.last(before: noon)).to eq(noon - 86_400)
      expect(daily.last(before: noon + 0.001)).to eq(noon)
    end

    it 'looks before now by default' do
      now = Time.now
      occurrence = cron('* * * * *').last
      expect(occurrence).to be < now
      expect(occurrence).to be >= now - 60
    end
  end

  describe '#each' do
    it 'returns an endless enumerator without a block' do
      enumerator = daily.each(after: Time.utc(2024, 1, 1))
      expect(enumerator).to be_a(Enumerator)
      expect(enumerator.first(2)).to eq([Time.utc(2024, 1, 1, 12, 30), Time.utc(2024, 1, 2, 12, 30)])
      expect(enumerator.lazy.select(&:sunday?).first).to eq(Time.utc(2024, 1, 7, 12, 30))
    end

    it 'yields the occurrences after the time to a block' do
      occurrences = []
      daily.each(after: Time.utc(2024, 1, 1)) do |time|
        break if time.day > 3

        occurrences << time.day
      end
      expect(occurrences).to eq([1, 2, 3])
    end

    it 'finds Friday the 13th' do
      fridays = cron('0 0 13 * *').each(after: Time.utc(2024, 1, 1)).lazy.select(&:friday?).first(3)
      expect(fridays).to eq([Time.utc(2024, 9, 13), Time.utc(2024, 12, 13), Time.utc(2025, 6, 13)])
    end

    it 'ends when the expression never matches' do
      expect(cron('0 0 30 2 *').each(after: Time.utc(2024, 1, 1)).to_a).to eq([])
    end
  end

  describe '#reverse_each' do
    it 'returns an endless enumerator of the occurrences before the time, the latest first' do
      expect(cron('@monthly').reverse_each(before: Time.utc(2024, 3, 1)).first(3))
        .to eq([Time.utc(2024, 2, 1), Time.utc(2024, 1, 1), Time.utc(2023, 12, 1)])
    end

    it 'goes back before 1970 and the Gregorian reform, with Gregorian dates' do
      expect(cron('0 0 1 1 *').last(before: Time.utc(1900, 6, 1))).to eq(Time.utc(1900, 1, 1))
      march = Date.new(1500, 3, 1, Date::GREGORIAN)..Date.new(1500, 3, 31, Date::GREGORIAN)
      mondays = cron('0 0 * * MON').in(march)
      expect(mondays.map(&:day)).to eq([5, 12, 19, 26]) # 1500-03-01 is a Thursday in the Gregorian calendar
      expect(mondays).to all(satisfy(&:monday?))
    end
  end

  describe '#match?' do
    it 'tells whether the job runs in the minute of the time' do
      expect(daily.match?(noon)).to be(true)
      expect(daily.match?(noon + 59)).to be(true)
      expect(daily.match?(noon + 60)).to be(false)
      expect(daily.match?(noon - 1)).to be(false)
    end

    it 'checks the day fields' do
      friday13 = cron('0 0 13 * FRI')
      expect(friday13.match?(Time.utc(2024, 1, 5))).to be(true) # a Friday
      expect(friday13.match?(Time.utc(2024, 2, 13))).to be(true) # a Tuesday, the 13th
      expect(friday13.match?(Time.utc(2024, 2, 14))).to be(false)
    end

    it 'reads the time in the time zone of the expression' do
      expect(cron('0 9 * * *', time_zone: '+09:00').match?(Time.utc(2024, 1, 1, 0))).to be(true)
      expect(cron('0 9 * * *', time_zone: '+09:00').match?(Time.utc(2024, 1, 1, 9))).to be(false)
    end

    it 'accepts a date as its first minute' do
      expect(cron('@daily').match?(Date.new(2024, 1, 1))).to be(true)
      expect(daily.match?(Date.new(2024, 1, 1))).to be(false)
    end

    it 'needs a time' do
      expect { daily.match?(Object.new) }.to raise_error(ArgumentError, /expected a Time/)
    end
  end

  describe 'results' do
    it 'are Time objects in the time zone of the expression' do
      time = cron('0 9 * * *', time_zone: '+05:30').next(after: Time.utc(2024, 1, 1))
      expect(time).to be_an_instance_of(Time)
      expect(time.to_s).to eq('2024-01-01 09:00:00 +0530')
    end
  end

  describe 'the expression' do
    it 'keeps the string and the time zone as given' do
      string = +' @daily '
      expression = CronCalc.new(string, time_zone: '+01:00')
      string << '*'
      expect(expression.cron_string).to eq(' @daily ')
      expect(expression.cron_string).to be_frozen
      expect(expression.time_zone).to eq('+01:00')
      expect(expression.to_s).to eq(' @daily ')
    end

    it 'shows them when inspected' do
      expect(CronCalc.new('* * * * *').inspect).to eq('#<CronCalc::Parser "* * * * *">')
      expect(CronCalc.new('@daily', time_zone: 'UTC').inspect).to eq('#<CronCalc::Parser "@daily" time_zone: "UTC">')
    end

    it 'is frozen, so it can be shared between threads' do
      expect(daily).to be_frozen
    end
  end
end
