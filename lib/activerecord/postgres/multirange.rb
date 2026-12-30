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
        def initialize!
          # Install patches when the gem is loaded
          install!

          # Hook into connection establishment to reload type map with our patches
          # This ensures multirange types are discovered and registered
          ActiveSupport.on_load(:active_record) do
            # Reload type map for existing connections
            if ActiveRecord::Base.connected?
              ActiveRecord::Base.connection_pool.connections.each do |conn|
                if conn.is_a?(ActiveRecord::ConnectionAdapters::PostgreSQLAdapter)
                  conn.reload_type_map
                end
              end
            end
          end

          # Also reload after each new connection is established
          if defined?(ActiveRecord::ConnectionAdapters::PostgreSQLAdapter)
            ActiveRecord::ConnectionAdapters::PostgreSQLAdapter.set_callback(
              :checkout,
              :after,
              ->{ reload_type_map },
              if: ->{ @type_map_reloaded_for_multirange.nil? }
            )
          end
        end

        private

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

        def check_postgres_version!
          # Multirange types were introduced in PostgreSQL 14
          # This will be checked when the adapter connects
        end

        def patch_adapter!
          return if @adapter_patched

          ActiveRecord::ConnectionAdapters::PostgreSQLAdapter.singleton_class.prepend(AdapterPatch)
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
