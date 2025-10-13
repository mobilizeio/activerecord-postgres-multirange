# frozen_string_literal: true

require "active_record"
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
          ActiveRecord::ConnectionAdapters::PostgreSQLAdapter.prepend(AdapterPatch)
          ActiveRecord::ConnectionAdapters::PostgreSQLAdapter.prepend(AdapterQueriesPatch)
        end

        def patch_type_map_initializer!
          ActiveRecord::ConnectionAdapters::PostgreSQL::OID::TypeMapInitializer.prepend(TypeMapInitializerPatch)
        end

        def patch_schema_definitions!
          # Patch both TableDefinition (for create_table) and Table (for change_table)
          ActiveRecord::ConnectionAdapters::PostgreSQL::ColumnMethods.include(ColumnMethods)
        end
      end
    end
  end
end

# Auto-install when required
ActiveRecord::Postgres::Multirange.install!
