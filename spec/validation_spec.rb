# frozen_string_literal: true

RSpec.describe CronCalc do
  let(:error_message) { 'Cron expression is not supported or invalid' }

  it 'returns a parser' do
    expect(described_class.new('* * * * *')).to be_a(CronCalc::Parser)
  end

  describe 'invalid expressions' do
    {
      'step 0 in minutes' => '*/0 * * * *',
      'step 0 in hours' => '* */0 * * *',
      'step 0 in days' => '* * */0 * *',
      'step 0 in months' => '* * * */0 *',
      'step 0 in wdays' => '* * * * */0',
      'day 0' => '0 0 0 * *',
      'minute 60' => '60 * * * *',
      'hour 24' => '0 24 * * *',
      'day 32' => '0 0 32 * *',
      'month 0' => '0 0 1 0 *',
      'month 13' => '0 0 1 13 *',
      'wday 7' => '0 0 * * 7',
      'three digits' => '005 * * * *',
      'negative value' => '-1 * * * *',
      'month name in wdays' => '0 0 * * JAN',
      'wday name in months' => '0 0 * MON *',
      'name in minutes' => 'MON * * * *',
      'lowercase month name' => '0 0 * jan *',
      'lowercase wday name' => '0 0 * * mon',
      'full month name' => '0 0 * JANUARY *',
      'empty list element' => '0 1,,2 * * *',
      'trailing comma' => '0 1, * * *',
      'leading comma' => '0 ,1 * * *',
      'open range' => '0 1- * * *',
      'range of three values' => '1-2-3 * * * *',
      'range with step' => '0-30/10 * * * *',
      'value with step' => '5/15 * * * *',
      'step in a list' => '*/5,10 * * * *',
      'star in a list' => '*,5 * * * *',
      'four fields' => '* * * *',
      'six fields' => '* * * * * *',
      'four fields and a trailing space' => '* * * * ',
      'four fields and a leading space' => ' * * * *',
      'four fields and a double space' => '* *  * *',
      'double space' => '0  0 * * *',
      'leading space' => ' 0 0 * * *',
      'trailing space' => '0 0 * * * ',
      'trailing newline' => "0 0 * * *\n",
      'tab separator' => "0\t0 * * *",
      'empty string' => '',
      'unknown predefined definition' => '@every',
      'uppercase predefined definition' => '@DAILY',
      'predefined definition with a space' => '@daily ',
      'nil' => nil,
      'integer' => 5,
      'symbol' => :@daily
    }.each do |description, cron_string|
      it "rejects #{description}: #{cron_string.inspect}" do
        expect { described_class.new(cron_string) }.to raise_error(CronCalc::Error, error_message)
      end
    end
  end

  describe 'valid expressions' do
    [
      '* * * * *',
      '0 0 1 1 0',
      '59 23 31 12 6',
      '00 00 1 1 0',
      '0-59 0-23 1-31 1-12 0-6',
      '*/1 */1 */1 */1 */1',
      '*/59 */23 */31 */12 */6',
      '1,2,3 1-2,5 1,15-20,31 JAN,MAR-MAY,12 SUN,MON-WED,6',
      '0 0 1 JAN-3 MON-5',
      '0 0 10-5 * *',
      '@yearly', '@annually', '@monthly', '@weekly', '@daily', '@midnight', '@hourly'
    ].each do |cron_string|
      it "accepts #{cron_string.inspect}" do
        expect { described_class.new(cron_string) }.not_to raise_error
      end
    end

    # Accepted since 1.1: a leading zero in any numeric field and a step larger than the field's range
    ['0 0 05 * *', '0 0 1 05 *', '0 0 * * 05', '0 0 1 01-03 *', '*/60 * * * *', '* * * * */7'].each do |cron_string|
      it "accepts #{cron_string.inspect}" do
        expect { described_class.new(cron_string) }.not_to raise_error
      end
    end
  end

  describe CronCalc::Error do
    it 'is a RuntimeError, as raised before 1.1' do
      expect(described_class.superclass).to eq(RuntimeError)
    end

    it 'can still be rescued as a RuntimeError' do
      expect { CronCalc.new('invalid') }.to raise_error(RuntimeError, 'Cron expression is not supported or invalid')
    end
  end

  describe '#cron_string' do
    it 'returns the expression' do
      expect(described_class.new('5 5 * * *').cron_string).to eq('5 5 * * *')
    end

    it 'returns a predefined definition expanded' do
      expect(described_class.new('@weekly').cron_string).to eq('0 0 * * 0')
    end
  end

  describe '#cron_parts' do
    it 'returns the fields with month and weekday names replaced by numbers' do
      expect(described_class.new('5 5 1-8 FEB TUE-THU').cron_parts).to eq(
        minutes: '5', hours: '5', days: '1-8', months: '2', wdays: '2-4'
      )
    end
  end

  describe 'a frozen parser' do
    let(:parser) { described_class.new('5 5 * FEB MON').freeze }

    it 'can still be used' do
      expect(parser.cron_parts).to eq(minutes: '5', hours: '5', days: '*', months: '2', wdays: '1')
      expect(parser.next(after: Time.new(2024, 1, 1))).to eq([Time.new(2024, 2, 5, 5, 5)])
    end
  end
end
