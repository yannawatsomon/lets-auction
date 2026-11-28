# Production keeps Solid Cache, Queue and Cable in databases of their own, built on the first boot
# from db/*_schema.rb (config/database.yml). Nothing else in the suite loads those files, so a
# statement PostgreSQL rejects would only show up during a deploy. Each load is rolled back with
# the test's transaction.
require "test_helper"

class SolidSchemasTest < ActiveSupport::TestCase
  TABLES = { "cache" => "solid_cache_entries", "queue" => "solid_queue_jobs", "cable" => "solid_cable_messages" }.freeze

  TABLES.each do |name, table|
    test "db/#{name}_schema.rb loads on PostgreSQL" do
      was = ActiveRecord::Migration.verbose
      ActiveRecord::Migration.verbose = false
      load Rails.root.join("db/#{name}_schema.rb").to_s

      assert ActiveRecord::Base.connection.table_exists?(table)
    ensure
      ActiveRecord::Migration.verbose = was
    end
  end
end
