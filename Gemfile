# frozen_string_literal: true

source "https://rubygems.org"

# Specify your gem's dependencies in activerecord-postgres-multirange.gemspec
gemspec

gem "rake", "~> 13.0"

gem "minitest", "~> 5.16"

gem "rubocop", "~> 1.21"

# Test against specific Rails version
# Set RAILS_VERSION environment variable to test different versions
# Example: RAILS_VERSION=7.1.3.2 bundle install
rails_version = ENV.fetch("RAILS_VERSION", "7.1.3.2")
gem "activerecord", rails_version
gem "activesupport", rails_version
