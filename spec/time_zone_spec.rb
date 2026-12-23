# frozen_string_literal: true

require 'tzinfo'
require 'active_support'
require 'active_support/time'

RSpec.describe 'Time zones' do
  def times(cron_string, time_zone, period) = cron(cron_string, time_zone:).in(period).map(&:to_s)

  describe 'time_zone:' do
    it 'uses the system time zone by default' do
      with_system_zone('Asia/Tokyo') do
        occurrence = CronCalc.new('0 9 * * *').next(after: Time.utc(2023, 12, 31, 12))
        expect(occurrence).to eq(Time.utc(2024, 1, 1, 0))
        expect(occurrence.utc_offset).to eq(9 * 3600)
      end
    end

    it 'follows the daylight saving time of the system time zone' do
      with_system_zone('Europe/Warsaw') do
        expect(CronCalc.new('30 2 * * *').in(Date.new(2024, 3, 30)..Date.new(2024, 3, 31)).map(&:to_s))
          .to eq(['2024-03-30 02:30:00 +0100', '2024-03-31 03:00:00 +0200'])
      end
    end

    it 'accepts UTC offsets' do
      after = Time.utc(2023, 12, 31, 12)
      expect(cron('0 9 * * *', time_zone: '+09:00').next(after:).to_s).to eq('2024-01-01 09:00:00 +0900')
      expect(cron('0 9 * * *', time_zone: '-03:30').next(after:).to_s).to eq('2023-12-31 09:00:00 -0330')
      expect(cron('0 9 * * *', time_zone: 'UTC').next(after:).to_s).to eq('2024-01-01 09:00:00 UTC')
    end

    it 'accepts zone names' do
      expect(times('0 12 1 1,7 *', 'Europe/Warsaw', Date.new(2024, 1, 1)..Date.new(2024, 12, 31)))
        .to eq(['2024-01-01 12:00:00 +0100', '2024-07-01 12:00:00 +0200'])
    end

    it 'accepts TZInfo and ActiveSupport time zones' do
      [TZInfo::Timezone.get('America/New_York'), ActiveSupport::TimeZone['Eastern Time (US & Canada)']].each do |zone|
        expect(cron('0 12 1 1,7 *', time_zone: zone).next(2, after: Time.utc(2024, 1, 1)).map(&:to_s))
          .to eq(['2024-01-01 12:00:00 -0500', '2024-07-01 12:00:00 -0400'])
      end
    end

    it 'shows the name of a zone object when inspected' do
      expect(CronCalc.new('@daily', time_zone: TZInfo::Timezone.get('Asia/Tokyo')).inspect)
        .to eq('#<CronCalc::Parser "@daily" time_zone: "Asia/Tokyo">')
      expect(CronCalc.new('@daily', time_zone: ActiveSupport::TimeZone['Warsaw']).inspect)
        .to eq('#<CronCalc::Parser "@daily" time_zone: "Europe/Warsaw">')
    end

    it 'accepts ActiveSupport::TimeWithZone times' do
      zone = ActiveSupport::TimeZone['Europe/Warsaw']
      expression = cron('30 12 * * *', time_zone: zone)
      expect(expression.next(after: zone.local(2024, 6, 1, 12, 30))).to eq(Time.utc(2024, 6, 2, 10, 30))
      expect(expression.last(before: zone.local(2024, 6, 1, 12, 31))).to eq(Time.utc(2024, 6, 1, 10, 30))
      expect(expression.in(zone.local(2024, 6, 1)..zone.local(2024, 6, 2, 23, 59)).size).to eq(2)
      expect(expression.match?(zone.local(2024, 6, 1, 12, 30, 15))).to be(true)
    end

    it 'rejects unknown and unsupported zones' do
      expect { CronCalc.new('* * * * *', time_zone: 'Mars/Phobos') }
        .to raise_error(CronCalc::Error, 'Unknown time zone "Mars/Phobos"')
      expect { CronCalc.new('* * * * *', time_zone: '+25:00') }.to raise_error(CronCalc::Error, /Unknown time zone/)
      expect { CronCalc.new('* * * * *', time_zone: 3600) }
        .to raise_error(CronCalc::Error, 'Unsupported time zone 3600')
    end

    it 'explains that zone names need the tzinfo gem' do
      zone = CronCalc.const_get(:Zone)
      allow_any_instance_of(zone).to receive(:require).with('tzinfo').and_raise(LoadError)
      expect { CronCalc.new('* * * * *', time_zone: 'Europe/Warsaw') }
        .to raise_error(CronCalc::Error, 'Time zone names such as "Europe/Warsaw" need the tzinfo gem')
    end
  end

  describe 'when the clock skips forward' do
    it 'runs a job set for a skipped time right after the change' do
      expect(times('30 2 * * *', 'Europe/Warsaw', Date.new(2024, 3, 30)..Date.new(2024, 4, 1)))
        .to eq(['2024-03-30 02:30:00 +0100', '2024-03-31 03:00:00 +0200', '2024-04-01 02:30:00 +0200'])
      expect(times('0 2 * * *', 'America/New_York', Date.new(2024, 3, 10)..Date.new(2024, 3, 10)))
        .to eq(['2024-03-10 03:00:00 -0400'])
    end

    it 'runs it once when several times are skipped, or when the time after the change matches too' do
      expect(times('0,30 2,3 * * *', 'Europe/Warsaw', Date.new(2024, 3, 31)..Date.new(2024, 3, 31)))
        .to eq(['2024-03-31 03:00:00 +0200', '2024-03-31 03:30:00 +0200'])
    end

    it 'skips the times of wildcard jobs, whose minute or hour field starts with *' do
      expect(times('30 * * * *', 'Europe/Warsaw', Time.utc(2024, 3, 31, 0)..Time.utc(2024, 3, 31, 2)))
        .to eq(['2024-03-31 01:30:00 +0100', '2024-03-31 03:30:00 +0200'])
      expect(times('*/30 2 * * *', 'Europe/Warsaw', Date.new(2024, 3, 31)..Date.new(2024, 3, 31))).to eq([])
    end

    it 'handles changes of half an hour' do
      expect(times('15 2 * * *', 'Australia/Lord_Howe', Date.new(2024, 10, 6)..Date.new(2024, 10, 6)))
        .to eq(['2024-10-06 02:30:00 +1100'])
    end

    it 'handles a change at midnight' do
      expect(times('0 0 * * *', 'America/Santiago', Date.new(2024, 9, 7)..Date.new(2024, 9, 8)))
        .to eq(['2024-09-07 00:00:00 -0400', '2024-09-08 01:00:00 -0300'])
      expect(times('0 * * * *', 'America/Santiago', Date.new(2024, 9, 8)..Date.new(2024, 9, 8)).first(2))
        .to eq(['2024-09-08 01:00:00 -0300', '2024-09-08 02:00:00 -0300'])
    end

    it 'moves an occurrence to the next day when the change ends at midnight' do
      nuuk = cron('30 23 * * *', time_zone: 'America/Nuuk') # 23:00 -02:00 becomes 00:00 -01:00
      expect(nuuk.in(Date.new(2024, 3, 29)..Date.new(2024, 3, 31)).map(&:to_s))
        .to eq(['2024-03-29 23:30:00 -0200', '2024-03-31 00:00:00 -0100', '2024-03-31 23:30:00 -0100'])
      expect(nuuk.next(after: Time.utc(2024, 3, 31, 0, 59)).to_s).to eq('2024-03-31 00:00:00 -0100')
      expect(nuuk.last(before: Time.utc(2024, 3, 31, 1, 1)).to_s).to eq('2024-03-31 00:00:00 -0100')
      expect(nuuk.match?(Time.utc(2024, 3, 31, 1))).to be(true)
    end

    it 'handles a skipped day' do
      expect(times('0 12 * * *', 'Pacific/Apia', Date.new(2011, 12, 29)..Date.new(2011, 12, 31)))
        .to eq(['2011-12-29 12:00:00 -1000', '2011-12-31 00:00:00 +1400', '2011-12-31 12:00:00 +1400'])
    end
  end

  describe 'when the clock goes back' do
    it 'runs a job set for a repeated time once' do
      expect(times('30 2 * * *', 'Europe/Warsaw', Date.new(2024, 10, 27)..Date.new(2024, 10, 27)))
        .to eq(['2024-10-27 02:30:00 +0200'])
      expect(times('30 1 * * *', 'America/New_York', Date.new(2024, 11, 3)..Date.new(2024, 11, 3)))
        .to eq(['2024-11-03 01:30:00 -0400'])
    end

    it 'runs wildcard jobs again in the repeated hour' do
      expect(times('30 * * * *', 'Europe/Warsaw', Time.utc(2024, 10, 26, 23)..Time.utc(2024, 10, 27, 3)))
        .to eq(['2024-10-27 01:30:00 +0200', '2024-10-27 02:30:00 +0200', '2024-10-27 02:30:00 +0100',
                '2024-10-27 03:30:00 +0100'])
      expect(times('* 2 * * *', 'Europe/Warsaw', Date.new(2024, 10, 27)..Date.new(2024, 10, 27)).size).to eq(120)
    end

    it 'goes through the repeated hour backward too' do
      expect(cron('30 * * * *', time_zone: 'Europe/Warsaw').last(3, before: Time.utc(2024, 10, 27, 2, 45)).map(&:to_s))
        .to eq(['2024-10-27 03:30:00 +0100', '2024-10-27 02:30:00 +0100', '2024-10-27 02:30:00 +0200'])
    end

    it 'handles changes of half an hour' do
      expect(times('45 1 * * *', 'Australia/Lord_Howe', Date.new(2024, 4, 7)..Date.new(2024, 4, 7)))
        .to eq(['2024-04-07 01:45:00 +1100'])
      expect(times('45 * * * *', 'Australia/Lord_Howe', Date.new(2024, 4, 7)..Date.new(2024, 4, 7)).first(3))
        .to eq(['2024-04-07 00:45:00 +1100', '2024-04-07 01:45:00 +1100', '2024-04-07 01:45:00 +1030'])
    end

    it 'keeps the order when the clock goes back to the previous day' do
      # In 1996, St. John's went back from 00:01 to 23:01 of the previous day
      st_johns = cron('*/30 * * * *', time_zone: 'America/St_Johns')
      expected = ['1996-10-26 23:30:00 -0230', '1996-10-27 00:00:00 -0230', '1996-10-26 23:30:00 -0330',
                  '1996-10-27 00:00:00 -0330', '1996-10-27 00:30:00 -0330']
      expect(st_johns.in(Time.utc(1996, 10, 27, 2)..Time.utc(1996, 10, 27, 4)).map(&:to_s)).to eq(expected)
      expect(st_johns.next(5, after: Time.utc(1996, 10, 27, 1, 59)).map(&:to_s)).to eq(expected)
      expect(st_johns.last(5, before: Time.utc(1996, 10, 27, 4, 1)).map(&:to_s)).to eq(expected.reverse)
    end
  end
end
