# frozen_string_literal: true

require_relative "lib/activerecord/postgres/multirange/version"

Gem::Specification.new do |spec|
  spec.name = "activerecord-postgres-multirange"
  spec.version = Activerecord::Postgres::Multirange::VERSION
  spec.authors = ["Kevin Fitzpatrick"]
  spec.email = ["kfitzpatrick@forj.ai"]

  spec.summary = "PostgreSQL int4multirange support for ActiveRecord"
  spec.description = "Adds PostgreSQL int4multirange type support to ActiveRecord for Rails 7.1.3.2+. " \
                     "Enables storing arrays of integer ranges in a single database column with full " \
                     "ActiveRecord integration including migrations, queries, and type casting."
  spec.homepage = "https://github.com/mobilizeio/activerecord-postgres-multirange"
  spec.license = "MIT"
  spec.required_ruby_version = ">= 3.0.0"

  spec.metadata["homepage_uri"] = spec.homepage
  spec.metadata["source_code_uri"] = "https://github.com/kfitzpatrick/activerecord-postgres-multirange"
  spec.metadata["changelog_uri"] = "https://github.com/kfitzpatrick/activerecord-postgres-multirange/blob/main/CHANGELOG.md"

  # Specify which files should be added to the gem when it is released.
  # The `git ls-files -z` loads the files in the RubyGem that have been added into git.
  gemspec = File.basename(__FILE__)
  spec.files = IO.popen(%w[git ls-files -z], chdir: __dir__, err: IO::NULL) do |ls|
    ls.readlines("\x0", chomp: true).reject do |f|
      (f == gemspec) ||
        f.start_with?(*%w[bin/ test/ spec/ features/ .git .circleci appveyor Gemfile])
    end
  end
  spec.bindir = "exe"
  spec.executables = spec.files.grep(%r{\Aexe/}) { |f| File.basename(f) }
  spec.require_paths = ["lib"]

  # Runtime dependencies
  spec.add_dependency "activerecord", ">= 7.1.3.2", "< 9.0"
  spec.add_dependency "pg", ">= 1.1"

  # Development dependencies
  spec.add_development_dependency "minitest", "~> 5.0"
  spec.add_development_dependency "rake", "~> 13.0"
  spec.add_development_dependency "rubocop", "~> 1.21"
end
