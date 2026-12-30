# frozen_string_literal: true

require "test_helper"

class MyTestModel < ActiveRecord::Base
  self.table_name = "my_test_models"
end

class Int4MultirangeTest < Minitest::Test
  def setup
    ActiveRecord::Postgres::Multirange.initialize!

    @connection = ActiveRecord::Base.connection
    @connection.create_table("my_test_models", force: true) do |t|
      t.int4multirange :my_column
    end
    MyTestModel.reset_column_information

    # Insert test data with various multirange scenarios
    one_to_ten_inc_twenty_to_thirty_inc_id = insert_multirange(my_column: "{[1,10],[20,30]}")
    one_to_ten_exc_twenty_to_thirty_exc_id = insert_multirange(my_column: "{[1,10),[20,30)}")
    one_to_infinity_inc_id = insert_multirange(my_column: "{[1,]}")
    empty_id = insert_multirange(my_column: "{}")
    effectively_nil_range_id = insert_multirange(my_column: "{[1,1)}")
    uninitialized_value_id = insert_multirange(my_column: nil)

    @new_multirange = MyTestModel.new
    @one_to_ten_inc_twenty_to_thirty_inc_multirange = MyTestModel.find(one_to_ten_inc_twenty_to_thirty_inc_id)
    @one_to_ten_exc_twenty_to_thirty_exc_multirange = MyTestModel.find(one_to_ten_exc_twenty_to_thirty_exc_id)
    @one_to_infinity_inc_multirange = MyTestModel.find(one_to_infinity_inc_id)
    @empty_multirange = MyTestModel.find(empty_id)
    @effectively_nil_multirange = MyTestModel.find(effectively_nil_range_id)
    @uninitialized_value_multirange = MyTestModel.find(uninitialized_value_id)
  end

  def teardown
    @connection.drop_table "my_test_models", if_exists: true
  end

  def test_data_type_of_int4multirange
    assert_equal :int4multirange, @one_to_ten_inc_twenty_to_thirty_inc_multirange.column_for_attribute(:my_column).type
  end

  def test_int4multirange_values
    assert_equal [1...11, 20...31], @one_to_ten_inc_twenty_to_thirty_inc_multirange.my_column
    assert_equal [1...10, 20...30], @one_to_ten_exc_twenty_to_thirty_exc_multirange.my_column
    assert_equal [1...Float::INFINITY], @one_to_infinity_inc_multirange.my_column
    assert_equal [], @empty_multirange.my_column  # Empty multirange {} returns []
    assert_equal [], @effectively_nil_multirange.my_column  # PostgreSQL normalizes effectively empty ranges to {}
    assert_nil @uninitialized_value_multirange.my_column
  end

  def test_create_int4multirange
    assert_equal_round_trip(@new_multirange, :my_column, [3...50, 100...200])
  end

  def test_update_int4multirange
    assert_equal_round_trip(@one_to_ten_inc_twenty_to_thirty_inc_multirange, :my_column, [6...10, 15...20])
    # Empty ranges get normalized to {} which deserializes to []
    assert_equal_round_trip(@one_to_ten_inc_twenty_to_thirty_inc_multirange, :my_column, [])
  end

  def test_dump_int4multirange
    # HACK: SchemaDumper#dump requires a Connection in ActiveRecord 7 but a Connection Pool in ActiveRecord 8.
    # We dynamically detect which version we are calling by inspecting the first parameter ([0])'s name ([1]).
    dump = ActiveRecord::SchemaDumper.method(:dump)
    connection_or_pool = dump.parameters[0][1] == :connection ? @connection : @connection.pool

    schema = dump.call(connection_or_pool, StringIO.new).string
    refute_match(/unknown type/, schema)
    assert_match(/t\.int4multirange "my_column"/, schema)
  end

  def test_create_single_range_in_multirange
    assert_equal_round_trip(@new_multirange, :my_column, [1...10])
  end

  def test_create_empty_multirange
    assert_equal_round_trip(@new_multirange, :my_column, [])
  end

  def test_where_by_attribute_with_multirange
    MyTestModel.delete_all
    multirange = [1...11, 20...31]
    record = MyTestModel.create!(my_column: multirange)
    assert_equal record, MyTestModel.where(my_column: multirange).take
  end

  def test_where_by_attribute_with_multirange_in_array
    MyTestModel.delete_all
    multirange = [1...11, 20...31]
    record = MyTestModel.create!(my_column: multirange)
    assert_equal record, MyTestModel.where(my_column: [multirange]).take
  end

  def test_update_all_with_multiranges
    MyTestModel.create!

    MyTestModel.update_all(my_column: [1...101, 200...301])

    assert_equal [1...101, 200...301], MyTestModel.first.my_column
  end

  def test_multiranges_correctly_escape_input
    multirange = ["-1".to_i...2]
    MyTestModel.update_all(my_column: multirange)

    # Verify that the multirange was properly escaped and can be retrieved
    record = MyTestModel.first
    assert_equal multirange, record.my_column
  end

  def test_infinity_values
    MyTestModel.delete_all
    MyTestModel.create!(my_column: [1..Float::INFINITY, -Float::INFINITY...0])

    record = MyTestModel.first

    assert_equal [-Float::INFINITY...0, 1...Float::INFINITY], record.my_column.sort_by(&:begin)
  end

  def test_endless_multirange_values
    MyTestModel.delete_all
    record = MyTestModel.create!(
      my_column: [1.., 100..200]
    )

    record = MyTestModel.find(record.id)

    # PostgreSQL normalizes [1,∞) and [100,201) to just [1,∞) since they overlap
    assert_equal [1...Float::INFINITY], record.my_column
  end

  def test_empty_string_multirange_values
    record = MyTestModel.create!(
      my_column: ""
    )

    record = MyTestModel.find(record.id)

    assert_nil record.my_column
  end

  def test_happy_path
    model = MyTestModel.create! my_column: [1...10, 5...30]
    assert_equal [1...30], model.reload.my_column

    curr_values = model.my_column
    new_values = curr_values + [100...200]
    model.update! my_column: new_values
    assert_equal [1...30, 100...200], model.reload.my_column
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
    value_sql = if values[:my_column].nil?
      "NULL"
    else
      "'#{values[:my_column]}'"
    end

    result = @connection.execute <<~SQL
      INSERT INTO my_test_models (
        my_column
      ) VALUES (
        #{value_sql}
      ) RETURNING id
    SQL
    result.first['id']
  end
end
