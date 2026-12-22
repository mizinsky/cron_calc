# frozen_string_literal: true

RSpec.describe CronCalc do
  it 'has a version number' do
    expect(CronCalc::VERSION).not_to be nil
  end

  describe '#in & #occurrences' do
    let(:subject) { described_class.new(cron_string).in(period) }

    context 'when "," is used' do
      let(:cron_string) { '30 22,23 * * *' }
      let(:period) { Time.new(2023, 11, 23)..Time.new(2023, 11, 27) }

      it do
        expect(subject).to eq([
                                Time.new(2023, 11, 23, 22, 30),
                                Time.new(2023, 11, 23, 23, 30),
                                Time.new(2023, 11, 24, 22, 30),
                                Time.new(2023, 11, 24, 23, 30),
                                Time.new(2023, 11, 25, 22, 30),
                                Time.new(2023, 11, 25, 23, 30),
                                Time.new(2023, 11, 26, 22, 30),
                                Time.new(2023, 11, 26, 23, 30)
                              ])
      end
    end

    context 'when day is used' do
      let(:cron_string) { '5 5 12 * *' }
      let(:period) { Time.new(2023, 11, 10)..Time.new(2024, 2, 20) }

      it do
        expect(subject).to eq([
                                Time.new(2023, 11, 12, 5, 5),
                                Time.new(2023, 12, 12, 5, 5),
                                Time.new(2024, 1, 12, 5, 5),
                                Time.new(2024, 2, 12, 5, 5)
                              ])
      end
    end

    context 'when month is used' do
      let(:cron_string) { '5 5 12 1 *' }
      let(:period) { Time.new(2023, 11, 10)..Time.new(2024, 2, 20) }

      it do
        expect(subject).to eq([
                                Time.new(2024, 1, 12, 5, 5)
                              ])
      end
    end

    context 'when range "-" is used' do
      let(:cron_string) { '5 5 15-17 * *' }
      let(:period) { Time.new(2023, 1, 10)..Time.new(2023, 2, 20) }

      it do
        expect(subject).to eq([
                                Time.new(2023, 1, 15, 5, 5),
                                Time.new(2023, 1, 16, 5, 5),
                                Time.new(2023, 1, 17, 5, 5),
                                Time.new(2023, 2, 15, 5, 5),
                                Time.new(2023, 2, 16, 5, 5),
                                Time.new(2023, 2, 17, 5, 5)
                              ])
      end
    end

    context 'when step "/" is used' do
      let(:cron_string) { '5 5 28 */3 *' }
      let(:period) { Time.new(2023, 1, 1)..Time.new(2024, 1, 31) }

      it do
        expect(subject).to eq([
                                Time.new(2023, 1, 28, 5, 5),
                                Time.new(2023, 4, 28, 5, 5),
                                Time.new(2023, 7, 28, 5, 5),
                                Time.new(2023, 10, 28, 5, 5),
                                Time.new(2024, 1, 28, 5, 5)
                              ])
      end
    end

    context 'when there is an occurrence with 0 minutes' do
      let(:cron_string) { '* 11-12 28 * *' }
      let(:period) { Time.new(2023, 1, 28, 11, 58)..Time.new(2023, 1, 28, 12, 2) }

      it do
        expect(subject).to eq([
                                Time.new(2023, 1, 28, 11, 58),
                                Time.new(2023, 1, 28, 11, 59),
                                Time.new(2023, 1, 28, 12),
                                Time.new(2023, 1, 28, 12, 1),
                                Time.new(2023, 1, 28, 12, 2)
                              ])
      end
    end

    context 'when invalid cron string is used' do
      let(:cron_string) { '* 40 * * *' }
      let(:period) { Time.new(2023, 1, 1)..Time.new(2023, 1, 2) }

      it do
        expect { subject }.to raise_error(RuntimeError, 'Cron expression is not supported or invalid')
      end
    end

    context 'when there is short month' do
      let(:cron_string) { '5 5 31 1,2,3,4 *' }
      let(:period) { Time.new(2023, 1, 1, 0, 0)..Time.new(2023, 6, 1, 0, 0) }

      it do
        expect(subject).to eq([
                                Time.new(2023, 1, 31, 5, 5),
                                Time.new(2023, 3, 31, 5, 5)
                              ])
      end
    end

    context 'when DOW (day of the week) is used' do
      let(:cron_string) { '5 5 * * 0' }
      let(:period) { Time.new(2024, 1, 1, 0, 0)..Time.new(2024, 2, 1, 0, 0) }

      it do
        expect(subject).to eq([
                                Time.new(2024, 1, 7, 5, 5),
                                Time.new(2024, 1, 14, 5, 5),
                                Time.new(2024, 1, 21, 5, 5),
                                Time.new(2024, 1, 28, 5, 5)
                              ])
      end
    end

    context 'when wdays excludes days of month' do
      let(:cron_string) { '5 5 14-22 * 0,6' }
      let(:period) { Time.new(2024, 1, 1, 0, 0)..Time.new(2024, 2, 1, 0, 0) }

      it do
        expect(subject).to eq([
                                Time.new(2024, 1, 14, 5, 5),
                                Time.new(2024, 1, 20, 5, 5),
                                Time.new(2024, 1, 21, 5, 5)
                              ])
      end
    end

    context 'when named months are used' do
      let(:cron_string) { '5 5 5 JAN,FEB *' }
      let(:period) { Time.new(2024, 1, 1, 0, 0)..Time.new(2024, 3, 31, 0, 0) }

      it do
        expect(subject).to eq([
                                Time.new(2024, 1, 5, 5, 5),
                                Time.new(2024, 2, 5, 5, 5)
                              ])
      end
    end

    context 'when named wdays are used' do
      let(:cron_string) { '5 5 1-8 FEB TUE-THU' }
      let(:period) { Time.new(2024, 1, 1, 0, 0)..Time.new(2024, 3, 31, 0, 0) }

      it do
        expect(subject).to eq([
                                Time.new(2024, 2, 1, 5, 5),
                                Time.new(2024, 2, 6, 5, 5),
                                Time.new(2024, 2, 7, 5, 5),
                                Time.new(2024, 2, 8, 5, 5)
                              ])
      end
    end

    context 'when predefined definition @daily is used' do
      let(:cron_string) { '@daily' }
      let(:period) { Time.new(2024, 1, 1, 0, 0)..Time.new(2024, 1, 4, 15, 0) }

      it do
        expect(subject).to eq([
                                Time.new(2024, 1, 1, 0, 0),
                                Time.new(2024, 1, 2, 0, 0),
                                Time.new(2024, 1, 3, 0, 0),
                                Time.new(2024, 1, 4, 0, 0)
                              ])
      end
    end

    context 'when predefined definition @weekly is used' do
      let(:cron_string) { '@weekly' }
      let(:period) { Time.new(2024, 1, 1, 0, 0)..Time.new(2024, 2, 1, 0, 0) }

      it do
        expect(subject).to eq([
                                Time.new(2024, 1, 7, 0, 0),
                                Time.new(2024, 1, 14, 0, 0),
                                Time.new(2024, 1, 21, 0, 0),
                                Time.new(2024, 1, 28, 0, 0)
                              ])
      end
    end

    context 'when predefined definition @monthly is used' do
      let(:cron_string) { '@monthly' }
      let(:period) { Time.new(2024, 1, 1, 0, 0)..Time.new(2024, 3, 1, 0, 0) }

      it do
        expect(subject).to eq([
                                Time.new(2024, 1, 1, 0, 0),
                                Time.new(2024, 2, 1, 0, 0),
                                Time.new(2024, 3, 1, 0, 0)
                              ])
      end
    end

    context 'when predefined definition @annually is used' do
      let(:cron_string) { '@annually' }
      let(:period) { Time.new(2024, 1, 1, 0, 0)..Time.new(2026, 2, 1, 0, 0) }

      it do
        expect(subject).to eq([
                                Time.new(2024, 1, 1, 0, 0),
                                Time.new(2025, 1, 1, 0, 0),
                                Time.new(2026, 1, 1, 0, 0)
                              ])
      end
    end

    context 'when predefined definition @hourly is used' do
      let(:cron_string) { '@hourly' }
      let(:period) { Time.new(2024, 1, 1, 0, 0)..Time.new(2024, 1, 1, 5, 50) }

      it do
        expect(subject).to eq([
                                Time.new(2024, 1, 1, 0, 0),
                                Time.new(2024, 1, 1, 1, 0),
                                Time.new(2024, 1, 1, 2, 0),
                                Time.new(2024, 1, 1, 3, 0),
                                Time.new(2024, 1, 1, 4, 0),
                                Time.new(2024, 1, 1, 5, 0)
                              ])
      end
    end

    context 'when ,- are used in single cron part' do
      let(:cron_string) { '5 5 1,4-6 * *' }
      let(:period) { Time.new(2024, 1, 1, 0, 0)..Time.new(2024, 1, 7, 23, 50) }

      it do
        expect(subject).to eq([
                                Time.new(2024, 1, 1, 5, 5),
                                Time.new(2024, 1, 4, 5, 5),
                                Time.new(2024, 1, 5, 5, 5),
                                Time.new(2024, 1, 6, 5, 5)
                              ])
      end
    end

    context 'when -, are used in single cron part' do
      let(:cron_string) { '5 5 7-9,27,30 * *' }
      let(:period) { Time.new(2024, 1, 1, 0, 0)..Time.new(2024, 2, 1, 0, 0) }

      it do
        expect(subject).to eq([
                                Time.new(2024, 1, 7, 5, 5),
                                Time.new(2024, 1, 8, 5, 5),
                                Time.new(2024, 1, 9, 5, 5),
                                Time.new(2024, 1, 27, 5, 5),
                                Time.new(2024, 1, 30, 5, 5)
                              ])
      end
    end

    context 'when * and / are used in single cron part for minutes' do
      let(:cron_string) { '*/15 * * * *' }
      let(:period) { Time.new(2024, 1, 1, 0, 0)..Time.new(2024, 1, 1, 1, 20) }

      it do
        expect(subject).to eq([
                                Time.new(2024, 1, 1, 0, 0),
                                Time.new(2024, 1, 1, 0, 15),
                                Time.new(2024, 1, 1, 0, 30),
                                Time.new(2024, 1, 1, 0, 45),
                                Time.new(2024, 1, 1, 1, 0),
                                Time.new(2024, 1, 1, 1, 15)
                              ])
      end
    end

    context 'when * and / are used in single cron part for days' do
      let(:cron_string) { '5 5 */5 * *' }
      let(:period) { Time.new(2024, 1, 1, 0, 0)..Time.new(2024, 1, 29, 0, 0) }

      it do
        expect(subject).to eq([
                                Time.new(2024, 1, 1, 5, 5),
                                Time.new(2024, 1, 6, 5, 5),
                                Time.new(2024, 1, 11, 5, 5),
                                Time.new(2024, 1, 16, 5, 5),
                                Time.new(2024, 1, 21, 5, 5),
                                Time.new(2024, 1, 26, 5, 5)
                              ])
      end
    end

    context 'when complex cron string' do
      let(:cron_string) { '5 5 */15 */3 MON-TUE,SAT' }
      let(:period) { Time.new(2024, 1, 1, 0, 0)..Time.new(2025, 1, 1, 0, 0) }

      it do
        expect(subject).to eq([
                                Time.new(2024, 1, 1, 5, 5),
                                Time.new(2024, 1, 16, 5, 5),
                                Time.new(2024, 4, 1, 5, 5),
                                Time.new(2024, 4, 16, 5, 5),
                                Time.new(2024, 7, 1, 5, 5),
                                Time.new(2024, 7, 16, 5, 5),
                                Time.new(2024, 10, 1, 5, 5)
                              ])
      end
    end

    context 'when the period has an exclusive end' do
      let(:cron_string) { '@daily' }
      let(:period) { Time.new(2024, 1, 1)...Time.new(2024, 1, 3) }

      it do
        expect(subject).to eq([
                                Time.new(2024, 1, 1),
                                Time.new(2024, 1, 2)
                              ])
      end
    end

    context 'when the period begins after it ends' do
      let(:cron_string) { '@daily' }
      let(:period) { Time.new(2024, 1, 3)..Time.new(2024, 1, 1) }

      it { expect(subject).to eq([]) }
    end

    context 'when the period bounds are in another time zone' do
      # The period begins on 31 Dec in local time, but already on 1 Jan in the zone of its bounds
      let(:cron_string) { '0 23 * * *' }
      let(:zone) { Time.new(2023, 12, 31).utc_offset + (5 * 60 * 60) }
      let(:period) { Time.new(2023, 12, 31, 20, 30).getlocal(zone)..Time.new(2024, 1, 1, 8, 0).getlocal(zone) }

      it do
        expect(subject).to eq([
                                Time.new(2023, 12, 31, 23, 0)
                              ])
      end
    end

    context 'when every minute of a day is used' do
      let(:cron_string) { '* * * * *' }
      let(:period) { Time.new(2024, 1, 1)..Time.new(2024, 1, 2) }

      it 'includes both ends of the period' do
        expect(subject.size).to eq(1441)
        expect([subject.first, subject.last]).to eq([Time.new(2024, 1, 1), Time.new(2024, 1, 2)])
      end
    end

    context 'when the cron expression never fires' do
      let(:cron_string) { '0 0 30 2 *' }
      let(:period) { Time.new(2024, 1, 1)..Time.new(2028, 12, 31) }

      it { expect(subject).to eq([]) }
    end

    context 'when a leap day is used' do
      let(:cron_string) { '0 12 29 FEB *' }
      let(:period) { Time.new(2023, 1, 1)..Time.new(2028, 12, 31) }

      it do
        expect(subject).to eq([
                                Time.new(2024, 2, 29, 12, 0),
                                Time.new(2028, 2, 29, 12, 0)
                              ])
      end
    end

    context 'when step "/" is used for hours' do
      let(:cron_string) { '0 */6 * * *' }
      let(:period) { Time.new(2024, 1, 1)..Time.new(2024, 1, 1, 23, 59) }

      it do
        expect(subject).to eq([
                                Time.new(2024, 1, 1, 0, 0),
                                Time.new(2024, 1, 1, 6, 0),
                                Time.new(2024, 1, 1, 12, 0),
                                Time.new(2024, 1, 1, 18, 0)
                              ])
      end
    end

    context 'when step "/" is used for wdays' do
      let(:cron_string) { '0 0 * * */2' }
      let(:period) { Time.new(2024, 1, 1)..Time.new(2024, 1, 7, 23, 59) }

      it 'matches SUN, TUE, THU and SAT' do
        expect(subject).to eq([
                                Time.new(2024, 1, 2),
                                Time.new(2024, 1, 4),
                                Time.new(2024, 1, 6),
                                Time.new(2024, 1, 7)
                              ])
      end
    end

    context 'when the step is larger than the range' do
      let(:cron_string) { '*/60 0 1 1 *' }
      let(:period) { Time.new(2024, 1, 1)..Time.new(2024, 1, 1, 1, 0) }

      it do
        expect(subject).to eq([
                                Time.new(2024, 1, 1, 0, 0)
                              ])
      end
    end

    context 'when month names and numbers are mixed in a range' do
      let(:cron_string) { '0 0 1 JAN-3 *' }
      let(:period) { Time.new(2024, 1, 1)..Time.new(2024, 12, 31) }

      it do
        expect(subject).to eq([
                                Time.new(2024, 1, 1),
                                Time.new(2024, 2, 1),
                                Time.new(2024, 3, 1)
                              ])
      end
    end

    context 'when values in a list repeat or overlap' do
      let(:cron_string) { '0 0 1-3,2-4,3 1 *' }
      let(:period) { Time.new(2024, 1, 1)..Time.new(2024, 1, 31) }

      it 'returns every occurrence once' do
        expect(subject).to eq([
                                Time.new(2024, 1, 1),
                                Time.new(2024, 1, 2),
                                Time.new(2024, 1, 3),
                                Time.new(2024, 1, 4)
                              ])
      end
    end

    context 'when a range is reversed' do
      let(:cron_string) { '0 0 10-5,7 1 *' }
      let(:period) { Time.new(2024, 1, 1)..Time.new(2024, 1, 31) }

      it 'allows no values from that range' do
        expect(subject).to eq([
                                Time.new(2024, 1, 7)
                              ])
      end
    end

    context 'when values have leading zeros' do
      let(:cron_string) { '07 08 09 05 *' }
      let(:period) { Time.new(2024, 1, 1)..Time.new(2024, 12, 31) }

      it do
        expect(subject).to eq([
                                Time.new(2024, 5, 9, 8, 7)
                              ])
      end
    end

    context 'when the period is before 1582' do
      let(:cron_string) { '0 0 * 3 MON' }
      let(:period) { Time.new(1500, 3, 1)..Time.new(1500, 3, 31) }

      it 'uses the Gregorian calendar, like Time' do
        expect(subject).to eq([
                                Time.new(1500, 3, 5),
                                Time.new(1500, 3, 12),
                                Time.new(1500, 3, 19),
                                Time.new(1500, 3, 26)
                              ])
      end
    end

    context 'when the period is a range of dates' do
      let(:cron_string) { '0 0 * * *' }
      let(:period) { Date.new(2024, 1, 1)..Date.new(2024, 1, 3) }

      it 'does not raise, as in 1.0' do
        expect { subject }.not_to raise_error
      end
    end
  end

  describe '#next' do
    let(:subject) { described_class.new(cron_string).next(n, after: after) }
    let(:n) { 3 }
    let(:after) { Time.new(2024, 1, 1, 0, 0) }

    context 'when "," is used' do
      let(:cron_string) { '30 22,23 * * *' }

      it do
        expect(subject).to eq([
                                Time.new(2024, 1, 1, 22, 30),
                                Time.new(2024, 1, 1, 23, 30),
                                Time.new(2024, 1, 2, 22, 30)
                              ])
      end
    end

    context 'when count parameter is missing' do
      let(:subject) { described_class.new(cron_string).next(after: after) }
      let(:cron_string) { '30 22,23 * * *' }

      it do
        expect(subject).to eq([
                                Time.new(2024, 1, 1, 22, 30)
                              ])
      end
    end

    context 'when "after" matches the cron expression' do
      let(:cron_string) { '@daily' }

      it 'includes "after"' do
        expect(subject).to eq([
                                Time.new(2024, 1, 1),
                                Time.new(2024, 1, 2),
                                Time.new(2024, 1, 3)
                              ])
      end
    end

    context 'when "after" has seconds' do
      let(:cron_string) { '* * * * *' }
      let(:after) { Time.new(2024, 1, 1, 10, 0, 30) }

      it do
        expect(subject).to eq([
                                Time.new(2024, 1, 1, 10, 1),
                                Time.new(2024, 1, 1, 10, 2),
                                Time.new(2024, 1, 1, 10, 3)
                              ])
      end
    end

    context 'when occurrences cross the end of a year' do
      let(:cron_string) { '*/30 * * * *' }
      let(:after) { Time.new(2024, 12, 31, 23, 15) }

      it do
        expect(subject).to eq([
                                Time.new(2024, 12, 31, 23, 30),
                                Time.new(2025, 1, 1, 0, 0),
                                Time.new(2025, 1, 1, 0, 30)
                              ])
      end
    end

    context 'when count is 0' do
      let(:cron_string) { '* * * * *' }
      let(:n) { 0 }

      it { expect(subject).to eq([]) }
    end

    context 'when there are fewer occurrences than count within max_years' do
      let(:cron_string) { '0 0 13 * FRI' }
      let(:n) { 10 }
      let(:after) { Time.new(2023, 12, 20) }

      it 'returns those found in the default 5 years' do
        expect(subject.size).to eq(8)
        expect(subject.last).to eq(Time.new(2028, 10, 13))
      end
    end

    context 'when max_years is given' do
      let(:subject) { described_class.new('0 0 13 * FRI').next(10, after: Time.new(2023, 12, 20), max_years: 10) }

      it 'searches further' do
        expect(subject.size).to eq(10)
        expect(subject.last(2)).to eq([Time.new(2029, 4, 13), Time.new(2029, 7, 13)])
      end
    end

    context 'when a leap day is used' do
      let(:subject) { described_class.new('0 12 29 2 *').next(2, after: Time.new(2024, 3, 1), max_years: 10) }

      it do
        expect(subject).to eq([
                                Time.new(2028, 2, 29, 12, 0),
                                Time.new(2032, 2, 29, 12, 0)
                              ])
      end
    end

    context 'when the cron expression never fires' do
      let(:cron_string) { '0 0 30 2 *' }

      it { expect(subject).to eq([]) }
    end
  end

  describe '#last' do
    let(:subject) { described_class.new(cron_string).last(n, before: before) }
    let(:n) { 3 }
    let(:before) { Time.new(2024, 1, 1, 0, 0) }

    context 'when "," is used' do
      let(:cron_string) { '30 22,23 * * *' }

      it do
        expect(subject).to eq([
                                Time.new(2023, 12, 31, 23, 30),
                                Time.new(2023, 12, 31, 22, 30),
                                Time.new(2023, 12, 30, 23, 30)
                              ])
      end
    end

    context 'when count parameter is missing' do
      let(:subject) { described_class.new(cron_string).last(before: before) }
      let(:cron_string) { '30 22,23 * * *' }

      it do
        expect(subject).to eq([
                                Time.new(2023, 12, 31, 23, 30)
                              ])
      end
    end

    context 'when "before" matches the cron expression' do
      let(:cron_string) { '@daily' }

      it 'includes "before"' do
        expect(subject).to eq([
                                Time.new(2024, 1, 1),
                                Time.new(2023, 12, 31),
                                Time.new(2023, 12, 30)
                              ])
      end
    end

    context 'when every minute is used' do
      let(:cron_string) { '* * * * *' }
      let(:before) { Time.new(2024, 1, 1, 0, 1, 30) }

      it do
        expect(subject).to eq([
                                Time.new(2024, 1, 1, 0, 1),
                                Time.new(2024, 1, 1, 0, 0),
                                Time.new(2023, 12, 31, 23, 59)
                              ])
      end
    end

    context 'when a range of weekday names is used' do
      let(:cron_string) { '0 9 * * MON-FRI' }
      let(:before) { Time.new(2024, 1, 8, 8, 0) }

      it 'skips the weekend' do
        expect(subject).to eq([
                                Time.new(2024, 1, 5, 9, 0),
                                Time.new(2024, 1, 4, 9, 0),
                                Time.new(2024, 1, 3, 9, 0)
                              ])
      end
    end

    context 'when count is 0' do
      let(:cron_string) { '* * * * *' }
      let(:n) { 0 }

      it { expect(subject).to eq([]) }
    end

    context 'when a leap day is used' do
      let(:subject) { described_class.new('0 12 29 2 *').last(2, before: Time.new(2025, 1, 1), max_years: 10) }

      it do
        expect(subject).to eq([
                                Time.new(2024, 2, 29, 12, 0),
                                Time.new(2020, 2, 29, 12, 0)
                              ])
      end
    end

    context 'when the cron expression never fires' do
      let(:cron_string) { '0 0 30 2 *' }

      it { expect(subject).to eq([]) }
    end
  end
end
