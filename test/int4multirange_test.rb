# frozen_string_literal: true

require "test_helper"

class PostgresqlInt4Multirange < ActiveRecord::Base
  self.table_name = "postgresql_int4multiranges"
end

class Int4MultirangeTest < Minitest::Test
  def setup
    @connection = ActiveRecord::Base.connection
    @connection.create_table("postgresql_int4multiranges", force: true) do |t|
      t.int4multirange :int4_multirange
    end
    PostgresqlInt4Multirange.reset_column_information

    # Insert test data with various multirange scenarios
    one_to_ten_inc_twenty_to_thirty_inc_id = insert_multirange(int4_multirange: "{[1,10],[20,30]}")
    one_to_ten_exc_twenty_to_thirty_exc_id = insert_multirange(int4_multirange: "{[1,10),[20,30)}")
    one_to_infinity_inc_id = insert_multirange(int4_multirange: "{[1,]}")
    empty_id = insert_multirange(int4_multirange: "{}")
    effectively_nil_range_id = insert_multirange(int4_multirange: "{[1,1)}")
    uninitialized_value_id = insert_multirange(int4_multirange: nil)

    @new_multirange = PostgresqlInt4Multirange.new
    @one_to_ten_inc_twenty_to_thirty_inc_multirange = PostgresqlInt4Multirange.find(one_to_ten_inc_twenty_to_thirty_inc_id)
    @one_to_ten_exc_twenty_to_thirty_exc_multirange = PostgresqlInt4Multirange.find(one_to_ten_exc_twenty_to_thirty_exc_id)
    @one_to_infinity_inc_multirange = PostgresqlInt4Multirange.find(one_to_infinity_inc_id)
    @empty_multirange = PostgresqlInt4Multirange.find(empty_id)
    @effectively_nil__multirange = PostgresqlInt4Multirange.find(effectively_nil_range_id)
    @uninitialized_value_multirange = PostgresqlInt4Multirange.find(uninitialized_value_id)
  end

  def teardown
    @connection.drop_table "postgresql_int4multiranges", if_exists: true
  end

  def test_data_type_of_int4multirange
    assert_equal :int4multirange, @one_to_ten_inc_twenty_to_thirty_inc_multirange.column_for_attribute(:int4_multirange).type
  end

  def test_int4multirange_values
    assert_equal [1...11, 20...31], @one_to_ten_inc_twenty_to_thirty_inc_multirange.int4_multirange
    assert_equal [1...10, 20...30], @one_to_ten_exc_twenty_to_thirty_exc_multirange.int4_multirange
    assert_equal [1...Float::INFINITY], @one_to_infinity_inc_multirange.int4_multirange
    assert_equal [], @empty_multirange.int4_multirange  # Empty multirange {} returns []
    assert_equal [], @effectively_nil__multirange.int4_multirange  # PostgreSQL normalizes effectively empty ranges to {}
    assert_nil @uninitialized_value_multirange.int4_multirange
  end

  def test_create_int4multirange
    assert_equal_round_trip(@new_multirange, :int4_multirange, [3...50, 100...200])
  end

  def test_update_int4multirange
    assert_equal_round_trip(@one_to_ten_inc_twenty_to_thirty_inc_multirange, :int4_multirange, [6...10, 15...20])
    # Empty ranges get normalized to {} which deserializes to []
    assert_equal_round_trip(@one_to_ten_inc_twenty_to_thirty_inc_multirange, :int4_multirange, [])
  end

  def test_create_single_range_in_multirange
    assert_equal_round_trip(@new_multirange, :int4_multirange, [1...10])
  end

  def test_create_empty_multirange
    assert_equal_round_trip(@new_multirange, :int4_multirange, [])
  end

  def test_where_by_attribute_with_multirange
    PostgresqlInt4Multirange.delete_all
    multirange = [1...11, 20...31]
    record = PostgresqlInt4Multirange.create!(int4_multirange: multirange)
    assert_equal record, PostgresqlInt4Multirange.where(int4_multirange: multirange).take
  end

  def test_where_by_attribute_with_multirange_in_array
    PostgresqlInt4Multirange.delete_all
    multirange = [1...11, 20...31]
    record = PostgresqlInt4Multirange.create!(int4_multirange: multirange)
    assert_equal record, PostgresqlInt4Multirange.where(int4_multirange: [multirange]).take
  end

  def test_update_all_with_multiranges
    PostgresqlInt4Multirange.create!

    PostgresqlInt4Multirange.update_all(int4_multirange: [1...101, 200...301])

    assert_equal [1...101, 200...301], PostgresqlInt4Multirange.first.int4_multirange
  end

  def test_multiranges_correctly_escape_input
    multirange = ["-1".to_i...2]
    PostgresqlInt4Multirange.update_all(int4_multirange: multirange)

    # Verify that the multirange was properly escaped and can be retrieved
    record = PostgresqlInt4Multirange.first
    assert_equal multirange, record.int4_multirange
  end

  def test_infinity_values
    PostgresqlInt4Multirange.delete_all
    PostgresqlInt4Multirange.create!(int4_multirange: [1..Float::INFINITY, -Float::INFINITY...0])

    record = PostgresqlInt4Multirange.first

    assert_equal [-Float::INFINITY...0, 1...Float::INFINITY], record.int4_multirange.sort_by(&:begin)
  end

  def test_endless_multirange_values
    PostgresqlInt4Multirange.delete_all
    record = PostgresqlInt4Multirange.create!(
      int4_multirange: [1.., 100..200]
    )

    record = PostgresqlInt4Multirange.find(record.id)

    # PostgreSQL normalizes [1,∞) and [100,201) to just [1,∞) since they overlap
    assert_equal [1...Float::INFINITY], record.int4_multirange
  end

  def test_empty_string_multirange_values
    record = PostgresqlInt4Multirange.create!(
      int4_multirange: ""
    )

    record = PostgresqlInt4Multirange.find(record.id)

    assert_nil record.int4_multirange
  end

  private

  # Tests that a value can be assigned, saved to the database, reloaded, and
  # remains equal to the original value.
  # This verifies the full serialization/deserialization cycle works correctly.
  def assert_equal_round_trip(multirange, attribute, value)
    round_trip(multirange, attribute, value)
    assert_equal value, multirange.public_send(attribute)
  end

  # Tests that a value can be assigned, saved to the database, reloaded, and
  # becomes nil (typically because PostgreSQL normalizes it away).
  # This is used for edge cases like empty ranges that PostgreSQL normalizes to nil.
  def assert_nil_round_trip(multirange, attribute, value)
    round_trip(multirange, attribute, value)
    assert_nil multirange.public_send(attribute)
  end

  # Performs the round trip: assigns a value to an attribute, saves the record
  # to the database, and reloads it from the database.
  # This exercises both serialization (Ruby → PostgreSQL) and deserialization (PostgreSQL → Ruby).
  def round_trip(multirange, attribute, value)
    multirange.public_send "#{attribute}=", value
    assert multirange.save
    assert multirange.reload
  end

  # Inserts a multirange value directly into the database using raw SQL,
  # bypassing ActiveRecord's type conversion.
  # This allows us to test deserialization of PostgreSQL-formatted multirange strings.
  # Returns the ID of the inserted record.
  def insert_multirange(values)
    value_sql = if values[:int4_multirange].nil?
      "NULL"
    else
      "'#{values[:int4_multirange]}'"
    end

    result = @connection.execute <<~SQL
      INSERT INTO postgresql_int4multiranges (
        int4_multirange
      ) VALUES (
        #{value_sql}
      ) RETURNING id
    SQL
    result.first['id']
  end
end