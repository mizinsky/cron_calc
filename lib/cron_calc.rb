# frozen_string_literal: true

require 'date'
require_relative 'cron_calc/version'
require_relative 'cron_calc/field'
require_relative 'cron_calc/days'
require_relative 'cron_calc/zone'
require_relative 'cron_calc/parser'

# Calculates when cron jobs run: the next and the last occurrences, or all of
# them in a period, the way cron itself runs them in the system time zone.
module CronCalc
  # Raised for an invalid cron expression. It is a RuntimeError, as in 1.x,
  # so existing `rescue RuntimeError` keeps working.
  class Error < RuntimeError; end

  PREDEFINED_DEFINITIONS = {
    '@yearly' => '0 0 1 1 *', '@annually' => '0 0 1 1 *',
    '@monthly' => '0 0 1 * *',
    '@weekly' => '0 0 * * 0',
    '@daily' => '0 0 * * *', '@midnight' => '0 0 * * *',
    '@hourly' => '0 * * * *'
  }.freeze

  private_constant :Field, :Days, :Zone

  # @param cron_string [String] five fields, such as "*/15 9-17 * * MON-FRI", or "@daily" etc.
  # @return [CronCalc::Parser]
  # @raise [CronCalc::Error] if the expression is invalid
  def self.new(cron_string) = Parser.new(cron_string)

  # Whether the cron expression is valid.
  def self.valid?(cron_string)
    Field.parse_expression(cron_string)
    true
  rescue Error
    false
  end
end
