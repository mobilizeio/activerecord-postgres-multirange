# frozen_string_literal: true

module ActiveRecord
  module Postgres
    module Multirange
      # Patches PostgreSQLAdapter to update SQL queries for type discovery
      # to include multirange types
      module AdapterQueriesPatch
        def load_types_queries(initializer, oids)
          # Build the base query with multirange support
          # In Rails 7.1, multirange types are not supported, so we need to add:
          #   - mr.rngsubtype: the element type OID for multiranges
          #   - r.rngmultitypid: the multirange type OID for ranges
          query = <<~SQL
            SELECT t.oid, t.typname, t.typelem, t.typdelim, t.typinput,
                   COALESCE(r.rngsubtype, mr.rngsubtype) AS rngsubtype,
                   r.rngmultitypid, t.typtype, t.typbasetype
            FROM pg_type as t
            LEFT JOIN pg_range as r ON t.oid = r.rngtypid
            LEFT JOIN pg_range as mr ON t.oid = mr.rngmultitypid
          SQL

          # Rails 7.1 uses yield, not return
          if oids
            yield query + "WHERE t.oid IN (%s)" % oids.join(", ")
          else
            yield query + initializer.query_conditions_for_known_type_names
            yield query + initializer.query_conditions_for_known_type_types
            yield query + initializer.query_conditions_for_array_types
          end
        end
      end
    end
  end
end