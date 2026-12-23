# frozen_string_literal: true

require_relative 'lib/cron_calc/version'

Gem::Specification.new do |spec|
  spec.name = 'cron_calc'
  spec.version = CronCalc::VERSION
  spec.authors = ['Jakub Miziński']
  spec.email = ['jakubmizinski@gmail.com']

  spec.summary = 'Calculates when cron jobs run, as cron itself runs them'
  spec.description = 'Calculates the next and the last runs of a cron expression, or all of them in a period, ' \
                     'in the system time zone, following the day matching and daylight saving time rules of cron.'
  spec.homepage = 'https://github.com/mizinsky/cron_calc'
  spec.license = 'MIT'
  spec.required_ruby_version = '>= 3.2'

  spec.metadata['source_code_uri'] = spec.homepage
  spec.metadata['changelog_uri'] = "#{spec.homepage}/blob/main/CHANGELOG.md"
  spec.metadata['bug_tracker_uri'] = "#{spec.homepage}/issues"
  spec.metadata['rubygems_mfa_required'] = 'true'

  # The gem contains the code, the RBS signatures and the documentation, as committed to git.
  spec.files = Dir.chdir(__dir__) do
    `git ls-files -z`.split("\x0").select do |file|
      file.start_with?('lib/', 'sig/') || %w[README.md CHANGELOG.md LICENSE.txt].include?(file)
    end
  end
  spec.require_paths = ['lib']
end
