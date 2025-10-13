# frozen_string_literal: true

module ActiveRecord
  module ConnectionAdapters
    module PostgreSQL
      module OID # :nodoc:
        class Multirange < Type::Value # :nodoc:
          attr_reader :subtype, :type

          def initialize(subtype, type = :multirange)
            @subtype = subtype
            @type = type
          end

          def type_cast_for_schema(value)
            value.inspect.gsub("Infinity", "::Float::INFINITY")
          end

          def cast_value(value)
            return if ["empty", ""].include? value
            return [] if value == "{}"
            return value unless value.is_a?(::String)

            parse_multirange(value)
          end

          def serialize(value)
            if value.is_a?(::Array)
              return "{}" if value.empty?

              formatted_ranges = value.map do |range|
                next range unless range.is_a?(::Range)

                # Skip empty ranges (e.g., 3...3) as PostgreSQL will normalize them away
                next if !range.begin.nil? && !range.end.nil? && range.exclude_end? && range.begin >= range.end

                from = serialize_bound(range.begin)
                to = serialize_bound(range.end)

                bracket_start = '['  # PostgreSQL ranges always use [ for inclusive start
                bracket_end = range.exclude_end? ? ')' : ']'

                "#{bracket_start}#{from},#{to}#{bracket_end}"
              end.compact

              # If all ranges were empty, return "{}" which will deserialize to []
              return "{}" if formatted_ranges.empty?

              "{#{formatted_ranges.join(',')}}"
            else
              super
            end
          end

          def ==(other)
            other.is_a?(Multirange) &&
              other.subtype == subtype &&
              other.type == type
          end

          def force_equality?(value)
            value.is_a?(::Array) && value.all? { |v| v.is_a?(::Range) }
          end

          private
            def parse_multirange(value)
              # Remove the outer braces
              inner = value[1..-2]
              return [] if inner.empty?

              ranges = []
              current_pos = 0

              while current_pos < inner.length
                # Find the start of the next range
                range_start = current_pos
                bracket_depth = 0
                in_quotes = false
                escape_next = false

                # Scan to find the complete range, handling nested brackets and quotes
                while current_pos < inner.length
                  char = inner[current_pos]

                  if escape_next
                    escape_next = false
                  elsif char == '\\'
                    escape_next = true
                  elsif char == '"'
                    in_quotes = !in_quotes
                  elsif !in_quotes
                    if char == '[' || char == '('
                      bracket_depth += 1
                    elsif char == ']' || char == ')'
                      bracket_depth -= 1
                      if bracket_depth == 0
                        # Found the end of this range
                        range_str = inner[range_start..current_pos]
                        ranges << parse_single_range(range_str)
                        current_pos += 1
                        # Skip comma if present
                        current_pos += 1 if current_pos < inner.length && inner[current_pos] == ','
                        break
                      end
                    end
                  end

                  current_pos += 1
                end
              end

              ranges
            end

            def parse_single_range(range_str)
              extracted = extract_bounds(range_str)
              from = type_cast_single(extracted[:from])
              to = type_cast_single(extracted[:to])

              if !infinity?(from) && extracted[:exclude_start]
                raise ArgumentError, "The Ruby Range object does not support excluding the beginning of a Range. (unsupported value: '#{range_str}')"
              end
              ::Range.new(*sanitize_bounds(from, to), extracted[:exclude_end])
            end

            def extract_bounds(value)
              from, to = value[1..-2].split(",", 2)
              {
                from:          (from == "" || from == "-infinity") ? infinity(negative: true) : unquote(from),
                to:            (to == "" || to == "infinity") ? infinity : unquote(to),
                exclude_start: value.start_with?("("),
                exclude_end:   value.end_with?(")")
              }
            end

            def type_cast_single(value)
              infinity?(value) ? value : @subtype.deserialize(value)
            end

            def type_cast_single_for_database(value)
              infinity?(value) ? value : @subtype.serialize(@subtype.cast(value))
            end

            def serialize_bound(value)
              if value.nil?
                ''
              elsif infinity?(value)
                '' # For integer types, infinity is represented as unbounded (empty string)
              else
                type_cast_single_for_database(value)
              end
            end

            INFINITE_FLOAT_RANGE = (-::Float::INFINITY)..(::Float::INFINITY) # :nodoc:

            def sanitize_bounds(from, to)
              [
                (from == -::Float::INFINITY && !INFINITE_FLOAT_RANGE.cover?(to)) ? nil : from,
                (to == ::Float::INFINITY && !INFINITE_FLOAT_RANGE.cover?(from)) ? nil : to
              ]
            end

            def unquote(value)
              if value.start_with?('"') && value.end_with?('"')
                unquoted_value = value[1..-2]
                unquoted_value.gsub!('""', '"')
                unquoted_value.gsub!("\\\\", "\\")
                unquoted_value
              else
                value
              end
            end

            def infinity(negative: false)
              if subtype.respond_to?(:infinity)
                subtype.infinity(negative: negative)
              elsif negative
                -::Float::INFINITY
              else
                ::Float::INFINITY
              end
            end

            def infinity?(value)
              value.respond_to?(:infinite?) && value.infinite?
            end
        end
      end
    end
  end
end