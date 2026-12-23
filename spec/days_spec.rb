# frozen_string_literal: true

RSpec.describe 'Day matching' do
  # 2024-12-01 is a Sunday; the Fridays are Dec 6, 13, 20, 27 and Jan 3, 10, 17, 24, 31
  def days(cron_string)
    cron(cron_string).in(Date.new(2024, 12, 1)..Date.new(2025, 1, 31)).map { |time| time.strftime('%m-%d') }
  end

  it 'runs on either day when both day fields are restricted' do
    expect(days('0 0 13 * FRI')).to eq(%w[12-06 12-13 12-20 12-27 01-03 01-10 01-13 01-17 01-24 01-31])
    expect(days('0 0 1-7 * MON').grep(/\A01-/)).to eq(%w[01-01 01-02 01-03 01-04 01-05 01-06 01-07 01-13 01-20 01-27])
  end

  it 'runs on the days of one field when the other is *' do
    expect(days('0 0 * * FRI')).to eq(%w[12-06 12-13 12-20 12-27 01-03 01-10 01-17 01-24 01-31])
    expect(days('0 0 13 * *')).to eq(%w[12-13 01-13])
  end

  it 'finds Friday the 13th by filtering the days of one field, as the README shows' do
    fridays = cron('0 0 13 * *').in(Date.new(2025, 1, 1)..Date.new(2026, 12, 31)).select(&:friday?)
    expect(fridays).to eq([Time.utc(2025, 6, 13), Time.utc(2026, 2, 13), Time.utc(2026, 3, 13), Time.utc(2026, 11, 13)])
  end

  it 'finds the first Monday and the last day of the month by filtering, as the README shows' do
    first_quarter = Date.new(2025, 1, 1)..Date.new(2025, 3, 31)
    expect(cron('0 9 1-7 * *').in(first_quarter).select(&:monday?))
      .to eq([Time.utc(2025, 1, 6, 9), Time.utc(2025, 2, 3, 9), Time.utc(2025, 3, 3, 9)])
    expect(cron('0 0 28-31 * *').in(first_quarter).select { |time| time.to_date.next_day.day == 1 })
      .to eq([Time.utc(2025, 1, 31), Time.utc(2025, 2, 28), Time.utc(2025, 3, 31)])
  end

  it 'runs on days that match both fields when one of them starts with *' do
    expect(days('0 0 */2 * FRI')).to eq(%w[12-13 12-27 01-03 01-17 01-31])
    expect(days('0 0 *,13 * FRI')).to eq(days('0 0 * * FRI'))
    expect(days('0 0 1-10 * */3')).to eq(%w[12-01 12-04 12-07 12-08 01-01 01-04 01-05 01-08])
  end

  it 'runs on either day when a restricted field covers every day' do
    expect(days('0 0 1-31 * FRI').size).to eq(62)
    expect(days('0 0 13 * 0-6').size).to eq(62)
  end

  it 'restricts both day fields by the month' do
    expect(cron('0 0 13 2 FRI').in(Date.new(2024, 1, 1)..Date.new(2024, 12, 31)).map(&:day)).to eq([2, 9, 13, 16, 23])
  end

  it 'skips days that a month does not have' do
    year = Date.new(2024, 1, 1)..Date.new(2024, 12, 31)
    expect(cron('0 0 31 * *').in(year).map(&:month)).to eq([1, 3, 5, 7, 8, 10, 12])
    expect(cron('0 0 29 2 *').in(Date.new(2023, 1, 1)..Date.new(2024, 12, 31))).to eq([Time.utc(2024, 2, 29)])
  end

  it 'finds no days for an expression that never matches' do
    expect(cron('0 0 30 2 *').next(after: Time.utc(2024, 1, 1))).to be_nil
    expect(cron('0 0 31 4,6,9,11 *').next(after: Time.utc(2024, 1, 1))).to be_nil
    expect(cron('0 0 30,31 FEB *').last(2, before: Time.utc(2024, 1, 1))).to eq([])
  end

  it 'still runs on matching week days when the day of month never exists' do
    expect(cron('0 0 30 2 MON').next(after: Time.utc(2024, 1, 1))).to eq(Time.utc(2024, 2, 5))
  end
end
