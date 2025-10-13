# frozen_string_literal: true

module ActiveRecord
  module Postgres
    module Multirange
      # Patches TypeMapInitializer to handle multirange type discovery and registration
      module TypeMapInitializerPatch
        def run(records)
          # Check if Rails already supports multiranges (7.2+)
          has_native_multirange = defined?(ActiveRecord::ConnectionAdapters::PostgreSQL::OID::Multirange) &&
                                   ActiveRecord::ConnectionAdapters::PostgreSQL::OID::Multirange.instance_methods.include?(:register_multirange_type)

          if has_native_multirange
            # Rails already has multirange support, just call super
            super
          else
            # Rails doesn't have multirange support, we need to add it
            # First call super to handle all standard types (ranges, enums, etc.)
            super

            # Then manually handle multiranges since Rails doesn't know about them
            nodes = records.reject { |row| @store.key? row["oid"].to_i }
            multiranges = nodes.select { |row| row["typtype"] == "m" }

            multiranges.each { |row| register_multirange_type(row) }
          end
        end

        def query_conditions_for_known_type_types
          # Add 'm' (multirange) to the list of known type types
          known_type_types = %w('r' 'e' 'd' 'm')
          <<~SQL % known_type_types.join(", ")
            WHERE
              t.typtype IN (%s)
          SQL
        end

        private

        def register_multirange_type(row)
          if subtype_oid = row["rngsubtype"]
            register_with_subtype(row["oid"], subtype_oid.to_i) do |subtype|
              ActiveRecord::ConnectionAdapters::PostgreSQL::OID::Multirange.new(subtype, row["typname"].to_sym)
            end
          end
        end
      end
    end
  end
end