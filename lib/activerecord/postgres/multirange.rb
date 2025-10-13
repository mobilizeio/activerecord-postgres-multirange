# frozen_string_literal: true

require "active_record"
require "active_record/connection_adapters/postgresql_adapter"
require_relative "multirange/version"
require_relative "multirange/oid/multirange"
require_relative "multirange/adapter_patch"
require_relative "multirange/adapter_queries_patch"
require_relative "multirange/type_map_initializer_patch"
require_relative "multirange/column_methods"

module ActiveRecord
  module Postgres
    module Multirange
      class Error < StandardError; end

      class << self
        def install!
          # Check PostgreSQL version requirement
          check_postgres_version!

          # Patch the PostgreSQL adapter
          patch_adapter!

          # Patch the type map initializer
          patch_type_map_initializer!

          # Add column methods to migrations
          patch_schema_definitions!

          # Load the OID handler
          require_relative "multirange/oid/multirange"
        end

        private

        def check_postgres_version!
          # Multirange types were introduced in PostgreSQL 14
          # This will be checked when the adapter connects
        end

        def patch_adapter!
          return if @adapter_patched
          ActiveRecord::ConnectionAdapters::PostgreSQLAdapter.prepend(AdapterPatch)
          ActiveRecord::ConnectionAdapters::PostgreSQLAdapter.prepend(AdapterQueriesPatch)
          @adapter_patched = true
        end

        def patch_type_map_initializer!
          return if @type_map_patched
          ActiveRecord::ConnectionAdapters::PostgreSQL::OID::TypeMapInitializer.prepend(TypeMapInitializerPatch)
          @type_map_patched = true
        end

        def patch_schema_definitions!
          return if @schema_patched
          # Patch both TableDefinition (for create_table) and Table (for change_table)
          ActiveRecord::ConnectionAdapters::PostgreSQL::ColumnMethods.include(ColumnMethods)
          @schema_patched = true
        end
      end
    end
  end
end

# Install patches when the gem is loaded
ActiveRecord::Postgres::Multirange.install!

# Hook into ActiveRecord's connection establishment to ensure types are loaded
ActiveSupport.on_load(:active_record) do
  ActiveRecord::Base.connection_pool.with_connection do |conn|
    # Force type map reload after our patches are in place
    conn.reload_type_map if conn.is_a?(ActiveRecord::ConnectionAdapters::PostgreSQLAdapter)
  end if ActiveRecord::Base.connected?
end
