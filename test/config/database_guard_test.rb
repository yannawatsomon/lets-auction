# Keeps development and test runs away from the wrong database: preparing the test database
# erases it (docs/specs/2026-11-28-foundation-design.md). Covers config/database_guard.rb.
require "test_helper"
require Rails.root.join("config/database_guard").to_s

class DatabaseGuardTest < ActiveSupport::TestCase
  DEV = "postgresql://u:p@db.example.invalid:5432/lets_auction_dev_a".freeze
  TST = "postgresql://u:p@db.example.invalid:5432/lets_auction_test_a".freeze
  BOTH = { "DEV_DATABASE_URL" => DEV, "TEST_DATABASE_URL" => TST }.freeze
  # A name that passes both naming rules, so only the one-database rule can refuse it.
  SHARED = "postgresql://u:p@db.example.invalid:5432/lets_auction_dev_test".freeze
  # The database the live site uses on the same server.
  LIVE = "postgresql://u:p@db.example.invalid:5432/railway".freeze

  def refused(env_name, env) = assert_raises(DatabaseGuard::Unsafe) { DatabaseGuard.check!(env_name:, env:) }
  def allowed(env_name, env) = assert_nil(DatabaseGuard.check!(env_name:, env:))

  test "DATABASE_URL is refused in development and test" do
    %w[development test].each { |name| refused(name, BOTH.merge("DATABASE_URL" => DEV)) }
  end

  test "test needs its own URL" do
    refused("test", { "DEV_DATABASE_URL" => DEV })
  end

  test "development needs its own URL" do
    refused("development", { "TEST_DATABASE_URL" => TST })
  end

  test "CI runs with only the test URL" do
    allowed("test", { "TEST_DATABASE_URL" => TST })
  end

  test "one database for both is refused, whatever the credentials" do
    same = SHARED.sub("u:p@", "other:secret@") + "?sslmode=require"
    error = refused("test", { "DEV_DATABASE_URL" => SHARED, "TEST_DATABASE_URL" => same })
    assert_match(/one database/, error.message)
  end

  test "test refuses a database not named for tests, such as the live one" do
    [ LIVE, DEV, TST.sub("_test_a", "_testing") ].each do |url|
      error = refused("test", { "TEST_DATABASE_URL" => url })
      assert_match(/TEST_DATABASE_URL must name/, error.message)
    end
  end

  test "development refuses a database not named for development, such as the live one" do
    [ LIVE, TST ].each do |url|
      error = refused("development", { "DEV_DATABASE_URL" => url })
      assert_match(/DEV_DATABASE_URL must name/, error.message)
    end
  end

  test "names without a personal suffix are allowed, as CI uses them" do
    allowed("test", { "TEST_DATABASE_URL" => TST.delete_suffix("_a") })
    allowed("development", { "DEV_DATABASE_URL" => DEV.delete_suffix("_a") })
  end

  test "PRIMARY_DATABASE_URL is refused too, because Rails applies it to the primary database" do
    refused("test", BOTH.merge("PRIMARY_DATABASE_URL" => DEV))
  end

  test "an omitted port means the default port" do
    error = refused("test", { "DEV_DATABASE_URL" => SHARED, "TEST_DATABASE_URL" => SHARED.sub(":5432", "") })
    assert_match(/one database/, error.message)
  end

  test "a URL that cannot be read is refused without echoing it" do
    broken = "postgresql://u:p w@db.example.invalid/lets_auction_test_a"
    error = refused("test", { "DEV_DATABASE_URL" => DEV, "TEST_DATABASE_URL" => broken })
    assert_no_match(/postgresql:|p w/, error.message)
    assert_nil error.cause
  end

  # Rails applies a URL's query options over its host, port and database name.
  test "a query option that could move the connection is refused without echoing it" do
    %w[database=railway dbname=railway host=other.example.invalid hostaddr=192.0.2.1 port=6000 service=live].each do |option|
      error = refused("test", { "TEST_DATABASE_URL" => "#{TST}?sslmode=require&#{option}" })
      assert_match(/TEST_DATABASE_URL has a query option/, error.message)
      assert_no_match(/railway|other\.example|192\.0\.2\.1|6000|=live/, error.message)
    end
    refused("development", { "DEV_DATABASE_URL" => "#{DEV}?database=railway" })
  end

  test "query options that only affect how to connect are allowed" do
    allowed("test", { "TEST_DATABASE_URL" => "#{TST}?sslmode=require&sslrootcert=system&connect_timeout=10" })
  end

  test "the error never contains a URL" do
    error = refused("test", BOTH.merge("DATABASE_URL" => DEV))
    assert_no_match(/postgresql:|u:p/, error.message)
  end

  test "production is not checked" do
    allowed("production", {})
  end
end
