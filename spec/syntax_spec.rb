# frozen_string_literal: true

RSpec.describe 'Cron syntax' do
  def occurrences(cron_string, period) = cron(cron_string).in(period)
  def minutes(field) = occurrences("#{field} 0 1 1 *", Time.utc(2024, 1, 1)...Time.utc(2024, 1, 1, 1)).map(&:min)
  def hours(field) = occurrences("0 #{field} 1 1 *", Date.new(2024, 1, 1)..Date.new(2024, 1, 1)).map(&:hour)
  def days(field) = occurrences("0 0 #{field} 1 *", Date.new(2024, 1, 1)..Date.new(2024, 1, 31)).map(&:day)
  def months(field) = occurrences("0 0 1 #{field} *", Date.new(2024, 1, 1)..Date.new(2024, 12, 31)).map(&:month)
  # 2024-01-07 is a Sunday, so the days of the week come out in order
  def wdays(field) = occurrences("0 0 * * #{field}", Date.new(2024, 1, 7)..Date.new(2024, 1, 13)).map(&:wday)

  describe 'values' do
    it 'accepts *, a value, a range and a list' do
      expect(minutes('*')).to eq((0..59).to_a)
      expect(minutes('7')).to eq([7])
      expect(minutes('10-13')).to eq([10, 11, 12, 13])
      expect(minutes('1,5,59')).to eq([1, 5, 59])
      expect(minutes('1-3,30,50-51')).to eq([1, 2, 3, 30, 50, 51])
    end

    it 'accepts leading zeros' do
      expect(minutes('05,007')).to eq([5, 7])
      expect(hours('09')).to eq([9])
    end

    it 'ignores repeated values' do
      expect(minutes('5,5,1-6')).to eq([1, 2, 3, 4, 5, 6])
    end

    it 'covers every field' do
      expect(hours('0,23')).to eq([0, 23])
      expect(days('1,31')).to eq([1, 31])
      expect(months('1,12')).to eq([1, 12])
      expect(wdays('0,6')).to eq([0, 6])
    end
  end

  describe 'steps' do
    it 'steps through the whole field after *' do
      expect(minutes('*/15')).to eq([0, 15, 30, 45])
      expect(hours('*/6')).to eq([0, 6, 12, 18])
      expect(days('*/10')).to eq([1, 11, 21, 31])
      expect(months('*/4')).to eq([1, 5, 9])
      expect(wdays('*/2')).to eq([0, 2, 4, 6])
    end

    it 'steps through a range' do
      expect(minutes('10-30/10')).to eq([10, 20, 30])
      expect(hours('9-17/4')).to eq([9, 13, 17])
      expect(minutes('0-4/3,58-59/1')).to eq([0, 3, 58, 59])
    end

    it 'accepts a step larger than the field' do
      expect(minutes('*/60')).to eq([0])
      expect(minutes('5-10/100')).to eq([5])
    end
  end

  describe 'names' do
    it 'accepts month names in any case' do
      expect(months('JAN,jun,Dec')).to eq([1, 6, 12])
      expect(months('mar-MAY')).to eq([3, 4, 5])
      expect(months('FEB-AUG/3')).to eq([2, 5, 8])
    end

    it 'accepts day of week names in any case' do
      expect(wdays('MON-FRI')).to eq([1, 2, 3, 4, 5])
      expect(wdays('sun,Sat')).to eq([0, 6])
      expect(wdays('mon-sun/3')).to eq([0, 1, 4])
    end

    it 'mixes names and numbers' do
      expect(months('1,FEB-3')).to eq([1, 2, 3])
    end
  end

  describe 'Sunday as 7' do
    it 'treats 7 as Sunday' do
      expect(wdays('7')).to eq([0])
      expect(wdays('0-7')).to eq((0..6).to_a)
      expect(wdays('5-7')).to eq([0, 5, 6])
    end

    it 'accepts ranges that end on Sunday' do
      expect(wdays('FRI-SUN')).to eq([0, 5, 6])
      expect(wdays('5-0')).to eq([0, 5, 6])
    end
  end

  describe 'whitespace' do
    it 'accepts several spaces, tabs and surrounding whitespace' do
      expect(cron(" 0  12\t* *   MON \n").next(after: Time.utc(2024, 1, 1))).to eq(Time.utc(2024, 1, 1, 12))
    end

    it 'separates fields only by spaces and tabs, as cron does' do
      expect(CronCalc.valid?("0 12\n* * MON")).to be(false)
      expect(CronCalc.valid?("0 12 * *\vMON")).to be(false)
    end
  end

  describe 'predefined definitions' do
    {
      '@yearly' => '0 0 1 1 *', '@annually' => '0 0 1 1 *', '@monthly' => '0 0 1 * *', '@weekly' => '0 0 * * 0',
      '@daily' => '0 0 * * *', '@midnight' => '0 0 * * *', '@hourly' => '0 * * * *'
    }.each do |definition, expression|
      it "runs #{definition} as #{expression}" do
        after = Time.utc(2024, 2, 15, 10, 30)
        expect(cron(definition).next(5, after:)).to eq(cron(expression).next(5, after:))
      end
    end
  end

  describe 'invalid expressions' do
    def error_for(cron_string)
      CronCalc.new(cron_string)
      nil
    rescue CronCalc::Error => e
      e.message.delete_prefix("Invalid cron expression #{cron_string.inspect}: ")
    end

    it 'raises CronCalc::Error, a RuntimeError as in 1.x, with the expression in the message' do
      expect { CronCalc.new('60 * * * *') }.to raise_error(
        CronCalc::Error, 'Invalid cron expression "60 * * * *": 60 is out of range 0-59 in the minute field'
      )
      expect(CronCalc::Error.superclass).to eq(RuntimeError)
    end

    it 'rejects values out of range' do
      expect(error_for('* 24 * * *')).to eq('24 is out of range 0-23 in the hour field')
      expect(error_for('* * 0 * *')).to eq('0 is out of range 1-31 in the day of month field')
      expect(error_for('* * 32 * *')).to eq('32 is out of range 1-31 in the day of month field')
      expect(error_for('* * * 13 *')).to eq('13 is out of range 1-12 in the month field')
      expect(error_for('* * * * 8')).to eq('8 is out of range 0-7 in the day of week field')
    end

    it 'rejects invalid values and names' do
      expect(error_for('a * * * *')).to eq('invalid value "a" in the minute field')
      expect(error_for('* * * JANUARY *')).to eq('invalid value "JANUARY" in the month field')
      expect(error_for('* * * * monday')).to eq('invalid value "monday" in the day of week field')
      expect(error_for('* * * MON *')).to eq('invalid value "MON" in the month field')
      expect(error_for('+5 * * * *')).to eq('invalid value "+5" in the minute field')
      expect(error_for('1.5 * * * *')).to eq('invalid value "1.5" in the minute field')
    end

    it 'rejects syntax of other cron implementations' do
      expect(error_for('? * * * *')).to eq('invalid value "?" in the minute field')
      expect(error_for('* * L * *')).to eq('invalid value "L" in the day of month field')
      expect(error_for('* * 15W * *')).to eq('invalid value "15W" in the day of month field')
      expect(error_for('* * * * 5#3')).to eq('invalid value "5#3" in the day of week field')
      expect(error_for('0~30 * * * *')).to eq('random ranges (~) are not supported in the minute field')
    end

    it 'rejects invalid steps' do
      expect(error_for('*/0 * * * *')).to eq('step "0" must be a positive number in the minute field')
      expect(error_for('*/x * * * *')).to eq('step "x" must be a positive number in the minute field')
      expect(error_for('*/ * * * *')).to eq('step "" must be a positive number in the minute field')
      expect(error_for('5/15 * * * *'))
        .to eq('a step needs * or a range before it, e.g. */15 or 0-30/15, not 5/15 in the minute field')
      expect(error_for('*/5/2 * * * *')).to eq('invalid element "*/5/2" in the minute field')
    end

    it 'rejects invalid ranges and lists' do
      expect(error_for('10-5 * * * *')).to eq('range 10-5 is reversed in the minute field')
      expect(error_for('* * * DEC-JAN *')).to eq('range DEC-JAN is reversed in the month field')
      expect(error_for('1-2-3 * * * *')).to eq('invalid range "1-2-3" in the minute field')
      expect(error_for('-5 * * * *')).to eq('invalid value "" in the minute field')
      expect(error_for('1,,2 * * * *')).to eq('invalid element "" in the minute field')
      expect(error_for('1, * * * *')).to eq('invalid element "" in the minute field')
    end

    it 'rejects a wrong number of fields' do
      expect(error_for('* * * *')).to eq('expected 5 fields, got 4')
      expect(error_for('0 * * * * *')).to eq('expected 5 fields, got 6')
      expect(error_for('')).to eq('expected 5 fields, got 0')
      expect(error_for('@daily *')).to eq('unknown definition @daily *')
    end

    it 'rejects unknown definitions and @reboot' do
      expect(error_for('@every_minute')).to eq('unknown definition @every_minute')
      expect(error_for('@reboot')).to eq('@reboot runs when cron starts, so it has no schedule')
    end

    it 'rejects anything but a String' do
      expect { CronCalc.new(nil) }.to raise_error(CronCalc::Error, 'Invalid cron expression nil: expected a String')
      expect { CronCalc.new(:daily) }.to raise_error(CronCalc::Error, /expected a String/)
    end

    it 'rejects strings that are not valid text' do
      expect(error_for("\xFF * * * *")).to eq('invalid byte sequence in UTF-8')
      expect(error_for('* * * * *'.encode('UTF-16LE'))).to eq('incompatible encoding UTF-16LE')
    end
  end
end
