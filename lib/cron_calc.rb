# frozen_string_literal: true

require 'date'
require_relative 'cron_calc/version'
require_relative 'cron_calc/field'
require_relative 'cron_calc/days'
require_relative 'cron_calc/zone'
require_relative 'cron_calc/parser'

# Calculates when cron jobs run: the next and the last occurrences, or all of
# them in a period, in any time zone, the way cron itself runs them.
module CronCalc
  # Raised for an invalid cron expression or time zone.
  class Error < StandardError; end

  PREDEFINED_DEFINITIONS = {
    '@yearly' => '0 0 1 1 *', '@annually' => '0 0 1 1 *',
    '@monthly' => '0 0 1 * *',
    '@weekly' => '0 0 * * 0',
    '@daily' => '0 0 * * *', '@midnight' => '0 0 * * *',
    '@hourly' => '0 * * * *'
  }.freeze

  private_constant :Field, :Days, :Zone

  # @param cron_string [String] five fields, such as "*/15 9-17 * * MON-FRI", or "@daily" etc.
  # @param time_zone [nil, String, Object] see CronCalc::Parser#initialize
  # @return [CronCalc::Parser]
  # @raise [CronCalc::Error] if the expression or the time zone is invalid
  def self.new(cron_string, time_zone: nil) = Parser.new(cron_string, time_zone:)

  # Whether the cron expression is valid.
  def self.valid?(cron_string)
    Field.parse_expression(cron_string)
    true
  rescue Error
    false
  end
end
