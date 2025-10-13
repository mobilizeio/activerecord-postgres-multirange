# frozen_string_literal: true

module ActiveRecord
  module Postgres
    module Multirange
      # Patches TypeMapInitializer to handle multirange type discovery and registration
      module TypeMapInitializerPatch
        def run(records)
          # First, run the parent implementation to handle standard types
          super

          # Then extract and register multirange types
          nodes = records.reject { |row| @store.key? row["oid"].to_i }
          multiranges = nodes.select { |row| row["typtype"] == "m" }

          multiranges.each { |row| register_multirange_type(row) }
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