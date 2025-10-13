# frozen_string_literal: true

module ActiveRecord
  module Postgres
    module Multirange
      # Patches PostgreSQLAdapter to add int4multirange to NATIVE_DATABASE_TYPES
      module AdapterPatch
        def native_database_types
          super.merge(
            int4multirange: { name: "int4multirange" }
          )
        end
      end
    end
  end
end