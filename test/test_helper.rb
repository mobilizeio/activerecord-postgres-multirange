# frozen_string_literal: true

$LOAD_PATH.unshift File.expand_path("../lib", __dir__)

require "active_record"
require "minitest/autorun"
require "activerecord-postgres-multirange"

# Database configuration
ActiveRecord::Base.establish_connection(
  adapter: "postgresql",
  database: ENV.fetch("DATABASE_NAME", "activerecord_postgres_multirange_test"),
  username: ENV["DATABASE_USER"],
  password: ENV["DATABASE_PASSWORD"],
  host: ENV.fetch("DATABASE_HOST", "localhost")
)

# Ensure we're using PostgreSQL 14+
def check_postgres_version
  version = ActiveRecord::Base.connection.select_value("SHOW server_version")
  major_version = version.split(".").first.to_i
  unless major_version >= 14
    raise "PostgreSQL 14 or higher is required for multirange support. Current version: #{version}"
  end
end

check_postgres_version

# Force reload of type map after our patches are in place
# This ensures multirange types are discovered and registered
ActiveRecord::Base.connection.reload_type_map
