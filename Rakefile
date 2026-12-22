# frozen_string_literal: true

require 'bundler/gem_tasks'
require 'rspec/core/rake_task'

RSpec::Core::RakeTask.new(:spec)

begin
  require 'rubocop/rake_task'

  RuboCop::RakeTask.new
  task default: %i[spec rubocop]
rescue LoadError # RuboCop is not installed on Ruby 2.6, see Gemfile
  task default: :spec
end
