# frozen_string_literal: true

# ActiveSupport changes Time, Date and DateTime for every spec file once it is loaded,
# so the other spec files also run without this one (see the Rakefile and the CI workflow).
require 'active_support'
require 'active_support/time'

RSpec.describe 'ActiveSupport' do
  let(:warsaw) { ActiveSupport::TimeZone['Europe/Warsaw'] }

  it 'accepts ActiveSupport time zones' do
    expect(cron('0 12 1 1,7 *', time_zone: ActiveSupport::TimeZone['Eastern Time (US & Canada)'])
      .next(2, after: Time.utc(2024, 1, 1)).map(&:to_s))
      .to eq(['2024-01-01 12:00:00 -0500', '2024-07-01 12:00:00 -0400'])
    expect(CronCalc.new('@daily', time_zone: ActiveSupport::TimeZone['Warsaw']).inspect)
      .to eq('#<CronCalc::Parser "@daily" time_zone: "Europe/Warsaw">')
  end

  it 'accepts ActiveSupport::TimeWithZone times' do
    expression = cron('30 12 * * *', time_zone: warsaw)
    expect(expression.next(after: warsaw.local(2024, 6, 1, 12, 30))).to eq(Time.utc(2024, 6, 2, 10, 30))
    expect(expression.last(before: warsaw.local(2024, 6, 1, 12, 31))).to eq(Time.utc(2024, 6, 1, 10, 30))
    expect(expression.in(warsaw.local(2024, 6, 1)..warsaw.local(2024, 6, 2, 23, 59)).size).to eq(2)
    expect(expression.match?(warsaw.local(2024, 6, 1, 12, 30, 15))).to be(true)
  end

  it 'accepts a period from a Time to a Date, which Ruby can build only with ActiveSupport' do
    daily = cron('30 12 * * *')
    expect(daily.in(Time.utc(2024, 1, 1, 13)..Date.new(2024, 1, 2))).to eq([Time.utc(2024, 1, 2, 12, 30)])
    expect(daily.in(Date.new(2024, 1, 1)..Time.utc(2024, 1, 1, 13))).to eq([Time.utc(2024, 1, 1, 12, 30)])
  end
end
