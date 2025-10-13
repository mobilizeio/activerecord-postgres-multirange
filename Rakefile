# frozen_string_literal: true

require "bundler/gem_tasks"
require "minitest/test_task"

Minitest::TestTask.create

require "rubocop/rake_task"

RuboCop::RakeTask.new

task default: %i[test rubocop]

# Database setup tasks
namespace :db do
  desc "Create test database"
  task :create do
    db_name = ENV.fetch("DATABASE_NAME", "activerecord_postgres_multirange_test")
    sh "createdb #{db_name}" do |ok, _|
      puts ok ? "Database #{db_name} created" : "Database #{db_name} already exists or could not be created"
    end
  end

  desc "Drop test database"
  task :drop do
    db_name = ENV.fetch("DATABASE_NAME", "activerecord_postgres_multirange_test")
    sh "dropdb #{db_name}" do |ok, _|
      puts ok ? "Database #{db_name} dropped" : "Database #{db_name} does not exist or could not be dropped"
    end
  end

  desc "Reset test database (drop and create)"
  task reset: [:drop, :create]
end
