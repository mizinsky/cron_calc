# frozen_string_literal: true

require 'cron_calc'

module Helpers
  # Runs the block in another system time zone, used by expressions without a time zone.
  def with_system_zone(zone)
    previous = ENV.fetch('TZ', nil)
    ENV['TZ'] = zone
    yield
  ensure
    previous ? ENV['TZ'] = previous : ENV.delete('TZ')
  end

  def cron(cron_string, time_zone: 'UTC') = CronCalc.new(cron_string, time_zone:)
end

RSpec.configure do |config|
  # Enable flags like --only-failures and --next-failure
  config.example_status_persistence_file_path = '.rspec_status'

  # Disable RSpec exposing methods globally on `Module` and `main`
  config.disable_monkey_patching!

  config.expect_with :rspec do |c|
    c.syntax = :expect
  end

  config.include Helpers
end
