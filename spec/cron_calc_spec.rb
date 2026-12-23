# frozen_string_literal: true

RSpec.describe CronCalc do
  it 'has a version number' do
    expect(CronCalc::VERSION).to eq('2.0.0')
  end

  describe '.new' do
    it 'returns an expression' do
      expect(CronCalc.new('* * * * *')).to be_an_instance_of(CronCalc::Parser)
      expect(CronCalc.new('* * * * *', time_zone: 'UTC').time_zone).to eq('UTC')
    end
  end

  describe '.valid?' do
    it 'tells whether a cron expression is valid' do
      expect(CronCalc.valid?('*/15 9-17 * * MON-FRI')).to be(true)
      expect(CronCalc.valid?('@daily')).to be(true)
      expect(CronCalc.valid?('0 0 30 2 *')).to be(true)
      expect(CronCalc.valid?('*/0 * * * *')).to be(false)
      expect(CronCalc.valid?('@reboot')).to be(false)
      expect(CronCalc.valid?('nonsense')).to be(false)
      expect(CronCalc.valid?(nil)).to be(false)
      expect(CronCalc.valid?("\xFF * * * *")).to be(false)
    end
  end

  it 'keeps its helper classes private' do
    expect { CronCalc::Field }.to raise_error(NameError)
    expect { CronCalc::Days }.to raise_error(NameError)
    expect { CronCalc::Zone }.to raise_error(NameError)
  end
end
