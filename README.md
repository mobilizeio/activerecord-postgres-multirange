# ActiveRecord PostgreSQL int4multirange Support

[![Tests](https://circleci.com/gh/mobilizeio/activerecord-postgres-multirange.svg?style=shield)](https://circleci.com/gh/mobilizeio/activerecord-postgres-multirange)
[![Gem Version](https://badge.fury.io/rb/activerecord-postgres-multirange.svg)](https://badge.fury.io/rb/activerecord-postgres-multirange)

Adds PostgreSQL `int4multirange` type support to ActiveRecord for Rails 7.1.3.2+.

**⚠️ IMPORTANT: This gem currently ONLY supports the `int4multirange` type.** Support for other multirange types (int8multirange, numrange multirange, etc.) may be added in future versions.

## What are Multiranges?

Multiranges are a PostgreSQL feature introduced in version 14 that allow you to store multiple non-overlapping ranges in a single database column. They're particularly useful for representing complex schedules, availability windows, or any scenario where you need to track multiple distinct ranges of values.

For example, a store's opening hours might be represented as:
- Monday-Friday: 9am-12pm and 1pm-5pm (lunch break)
- This can be stored as a single multirange: `{[9,12), [13,17)}`

## Requirements

- Ruby 3.0+
- Rails 7.1.3.2 or higher (tested up to 7.2.x)
- PostgreSQL 14+ (multirange types were introduced in PG 14)
- `pg` gem 1.1+

## Installation

Add this line to your application's Gemfile:

```ruby
gem 'activerecord-postgres-multirange'
```

And then execute:

```bash
bundle install
```

## Usage

Create an initializer to load the gem:

e.g. in config/initializers/activerecord_postgres_multirange.rb

```ruby
# frozen_string_literal: true

ActiveRecord::Postgres::Multirange.initialize!
```

### Migrations

Use `t.int4multirange` in your migrations to create an int4multirange column:

```ruby
class CreateSchedules < ActiveRecord::Migration[7.1]
  def change
    create_table :schedules do |t|
      t.string :name
      t.int4multirange :available_hours

      t.timestamps
    end
  end
end
```

### Models

Once you have an `int4multirange` column, you can use it like any other ActiveRecord attribute. Values are represented as **Ruby Arrays of Range objects**:

```ruby
class Schedule < ApplicationRecord
end

# Create a schedule with multiple availability windows
schedule = Schedule.create!(
  name: "Monday Office Hours",
  available_hours: [9...12, 13...17]  # 9am-12pm and 1pm-5pm
)

# Read the value (returns Array of Ranges)
schedule.available_hours
# => [9...12, 13...17]

# Update the value
schedule.update!(available_hours: [8...12, 14...18])

# Query by multirange value
Schedule.where(available_hours: [9...12, 13...17])

# Empty multiranges
schedule.update!(available_hours: [])  # No availability
schedule.available_hours  # => []

# Nil values
schedule.update!(available_hours: nil)  # Uninitialized
schedule.available_hours  # => nil
```

### Data Representation

| Ruby Value | PostgreSQL Storage | Notes |
|------------|-------------------|-------|
| `[1...11, 20...31]` | `{[1,11),[20,31)}` | Multiple ranges |
| `[1...10]` | `{[1,10)}` | Single range |
| `[]` | `{}` | Empty multirange |
| `nil` | `NULL` | Uninitialized column |
| `[1..Float::INFINITY]` | `{[1,)}` | Unbounded range |

### Important Behaviors

**PostgreSQL Normalization:**
PostgreSQL automatically normalizes multiranges:
- Overlapping ranges are merged: `{[1,5), [3,10)}` becomes `{[1,10)}`
- Empty ranges are removed: `{[1,1), [5,10)}` becomes `{[5,10)}`
- Ranges are sorted and made non-overlapping

```ruby
# PostgreSQL will normalize this
schedule.update!(available_hours: [1..10, 5..15, 20..30])
schedule.reload.available_hours
# => [1...16, 20...31]  # Overlapping ranges merged
```

**Inclusive vs. Exclusive Ranges:**
- For integer ranges, PostgreSQL normalizes `[1,10]` (inclusive) to `[1,11)` (exclusive)
- This gem returns Ruby exclusive ranges (`1...11`) to match Ruby conventions
- When saving, both `1..10` and `1...11` produce the same result in PostgreSQL

**Infinity Values:**
```ruby
# Unbounded ranges
schedule.update!(available_hours: [1..Float::INFINITY])
schedule.reload.available_hours  # => [1...Infinity]

# Both directions
schedule.update!(available_hours: [-Float::INFINITY...0, 1..Float::INFINITY])
schedule.reload.available_hours  # => [-Infinity...0, 1...Infinity]
```

### Advanced Queries

Use PostgreSQL's multirange operators in your queries:

```ruby
# Note: Advanced query operators require raw SQL in Rails 7.1
# Find schedules that overlap with a given range
Schedule.where("available_hours && int4multirange(int4range(10, 15))")

# Find schedules that contain a specific range
Schedule.where("available_hours @> int4multirange(int4range(11, 12))")

# Find non-empty schedules
Schedule.where("available_hours <> '{}'::int4multirange")
```

For more on multirange operators, see the [PostgreSQL documentation](https://www.postgresql.org/docs/current/functions-range.html).

## How It Works

This gem patches ActiveRecord's PostgreSQL adapter to add int4multirange support:

1. **Type Discovery**: Extends type discovery queries to include multirange types
2. **OID Handler**: Registers a custom `OID::Multirange` handler for serialization/deserialization
3. **Schema Definitions**: Adds `t.int4multirange` to migration DSL
4. **Native Type Support**: Includes int4multirange in the adapter's native database types

The patches are designed to be forward-compatible. If Rails gains native multirange support in the future, this gem will detect it and defer to Rails' implementation.

## Development

### Running Tests

```bash
# Create test database
bundle exec rake db:create

# Run test suite
bundle exec rake test

# Test against specific Rails version
RAILS_VERSION=7.1.3.2 bundle install
bundle exec rake test
```

### Testing Against Multiple Rails Versions

```bash
# Test Rails 7.1.3.2
RAILS_VERSION=7.1.3.2 bundle update activerecord activesupport
bundle exec rake test

# Test Rails 7.2.x
RAILS_VERSION=7.2.2.2 bundle update activerecord activesupport
bundle exec rake test
```

## Compatibility

| Rails Version | Status |
|--------------|--------|
| 7.1.3.2 | ✅ Tested |
| 7.2.x | ✅ Tested |
| 8.0+ | ⚠️ Not tested yet |

## Roadmap

- [ ] Support for other multirange types (int8multirange, nummultirange, etc.)
- [ ] Helper methods for range operations (overlap?, contains?, etc.)
- [ ] Arel support for multirange operators
- [ ] Rails 8.0 compatibility testing

## Why Only int4multirange?

We've initially focused on `int4multirange` because:
1. It covers the most common use case (integer ranges)
2. It allows us to thoroughly test and validate the implementation
3. Adding more types later is straightforward once the foundation is solid

If you need other multirange types, please open an issue describing your use case!

## Contributing

Bug reports and pull requests are welcome on GitHub at https://github.com/mobilizeio/activerecord-postgres-multirange.

1. Fork the repository
2. Create your feature branch (`git checkout -b my-new-feature`)
3. Write tests for your changes
4. Ensure all tests pass (`bundle exec rake test`)
5. Commit your changes (`git commit -am 'Add some feature'`)
6. Push to the branch (`git push origin my-new-feature`)
7. Create a new Pull Request

## Author's Notes

*But, Kevin, why a gem? Why not put it in the Rails app in the first place?*

Great question. Frankly, because it was easier to work on it in isolation. I started by writing it inside the core rails/rails repo as part of the ActiveRecord gem. Since it's just an extension of that gem this allowed me to focus on the functionality first. This is why the tests match the format and testing (minitest) that is used in the core rails repo.

I then went about extracting the code from core rails, because it was not the intention to continue developing past the point of suiting our needs. A gem was the easiest choice because it avoided having to figure out how I could A) fit it into our application and B) have to rewrite everything to fit the conventions of the mobilize/web-app repo. Then I could move on with my life and finish the story.

Or at least, that was what I was thinking at the time.

I do have some concerns about maintainability, but I believe those can be managed later when we've shipped video course activities which are already behind our initial goal dates.

## License

The gem is available as open source under the terms of the [MIT License](https://opensource.org/licenses/MIT).

## Acknowledgments

This implementation is based on the multirange support added to Rails core. Special thanks to the Rails team for the excellent foundation and the PostgreSQL team for creating such a powerful database.
