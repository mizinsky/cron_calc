# frozen_string_literal: true

require 'bundler/gem_tasks'
require 'rspec/core/rake_task'
require 'rubocop/rake_task'

RSpec::Core::RakeTask.new(:spec)

desc 'Run RSpec code examples without ActiveSupport, which changes Time and Date'
RSpec::Core::RakeTask.new('spec:without_active_support') do |task|
  task.exclude_pattern = 'spec/active_support_spec.rb'
end

RuboCop::RakeTask.new

desc 'Validate the RBS signatures in sig/'
task :rbs do
  sh 'rbs -r date -I sig validate'
end

task default: %i[spec spec:without_active_support rubocop rbs]
