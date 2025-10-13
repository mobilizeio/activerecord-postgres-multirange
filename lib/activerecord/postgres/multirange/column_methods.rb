# frozen_string_literal: true

module ActiveRecord
  module Postgres
    module Multirange
      # Adds int4multirange column method to migrations
      module ColumnMethods
        ##
        # :method: int4multirange
        # :call-seq: int4multirange(*names, **options)
        #
        # Defines an int4multirange column for storing arrays of integer ranges.
        #
        # Example:
        #   create_table :events do |t|
        #     t.int4multirange :time_slots
        #   end

        def int4multirange(*args, **options)
          args.each { |name| column(name, :int4multirange, **options) }
        end
      end
    end
  end
end