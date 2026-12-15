# frozen_string_literal: true

source 'https://rubygems.org'

# Specify your gem's dependencies in checkoff.gemspec
gemspec

# Security patches (bundler-audit)
gem 'activesupport', '~> 8.0.4', '>= 8.0.4.1'

group :development, :test do
  gem 'bundler'
  gem 'mdl'
  # minitest 6 removed Class#stub; keep 5.x until tests migrate to mocha
  gem 'minitest', '~> 5.25'
  gem 'minitest-profile'
  gem 'minitest-reporters'
  gem 'mocha', ['>= 2']
  # sord dependency
  gem 'parlour',
      github: 'apiology/parlour',
      branch: '2026-10-21'
  # Steep's integration branch includes upstream Steep master, which
  # needs unreleased rbs (RBS::Environment::TypeNameDependencies)
  gem 'rbs', github: 'ruby/rbs', branch: 'master'
  gem 'rspec'
  gem 'sord', # ['>= 6.0.0'] # ,
      github: 'apiology/sord',
      branch: 'sord-integration-2026-10-19'
  #   path: '../sord'
  # ensure version with branch coverage
  gem 'simplecov', ['>=0.18.0']
  gem 'simplecov_json_formatter'
  gem 'simplecov-lcov'
  # Open upstream PRs soutaro/steep#2334, #2335 (splat arguments) and
  # #2363 (union-of-tuples returns)
  gem 'steep',
      github: 'apiology/steep',
      branch: '2026-11-16'
  # need --exclude-files
  gem 'undercover', ['>=0.6.3']
  gem 'webmock'
end

group :development do
  gem 'brakeman'
  gem 'bump'
  gem 'bundler-audit'
  gem 'fasterer'
  gem 'overcommit', '~>0.72.0'
  gem 'punchlist', ['>=1.3.1']
  gem 'rubocop', ['~> 1.52']
  gem 'rubocop-minitest'
  gem 'rubocop-performance'
  gem 'rubocop-rake'
  gem 'rubocop-yard'
  # ensure version with RSpec/VerifiedDoubleReference
  gem 'rubocop-rspec', ['>=3.4.0']
  # Integration branch for several open upstream PRs, incl. #1231 (real
  # intersection type semantics for RBS `A & B`) and #1259/#1258 (flow-sensitive
  # narrowing fixes). See https://github.com/apiology/solargraph/pull/49
  gem 'solargraph',
      github: 'apiology/solargraph',
      branch: '2026-08-04'
  # Open upstream PR lsegal/yard#1749 (inline RBS comments into tags)
  gem 'yard',
      github: 'apiology/yard',
      branch: 'read-inline-rbs-comments'
end

# not a direct dependency - but updates a lot and confuses
# bump+overcommit+bundler when it unexpectedly updates during the
# CircleCI publish step
#
# https://app.circleci.com/pipelines/github/apiology/checkoff/1209/workflows/863fa0ce-097e-4a6b-a49f-f6ed62b29908/jobs/2320
gem 'mime-types', ['=3.5.1']
gem 'pry'
gem 'rake'
# ruby-asana gem is pending key bugfixes for checkoff as of
# 2021-07-29:
#
# See
#  https://github.com/Asana/ruby-asana/issues/109
#  https://github.com/Asana/ruby-asana/issues/110
#
gem 'asana',
    git: 'https://github.com/apiology/ruby-asana',
    branch: 'checkoff_fixes'

# gem 'asana', path: '/Users/broz/src/ruby-asana'

# cache_method 0.2.7 passes keyword arguments to cached methods as a
# positional Hash on Ruby 3; see
# https://github.com/seamusabshere/cache_method/pull/18
gem 'cache_method',
    git: 'https://github.com/apiology/cache_method',
    branch: 'ruby_3_support'
