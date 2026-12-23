# frozen_string_literal: true

require 'bundler/gem_tasks'
require 'rspec/core/rake_task'
require 'rubocop/rake_task'

RSpec::Core::RakeTask.new(:spec)
RuboCop::RakeTask.new

desc 'Validate the RBS signatures in sig/'
task :rbs do
  sh 'rbs -r date -I sig validate'
end

task default: %i[spec rubocop rbs]
