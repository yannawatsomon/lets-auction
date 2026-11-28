# Keeps development and test runs away from the wrong database: preparing the test database
# erases it (docs/specs/2026-11-28-foundation-design.md). Covers config/database_guard.rb.
require "test_helper"
require Rails.root.join("config/database_guard").to_s

class DatabaseGuardTest < ActiveSupport::TestCase
  DEV = "postgresql://u:p@db.example.invalid:5432/lets_auction_dev_a".freeze
  TST = "postgresql://u:p@db.example.invalid:5432/lets_auction_test_a".freeze
  BOTH = { "DEV_DATABASE_URL" => DEV, "TEST_DATABASE_URL" => TST }.freeze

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
    same = DEV.sub("u:p@", "other:secret@") + "?sslmode=require"
    refused("test", { "DEV_DATABASE_URL" => DEV, "TEST_DATABASE_URL" => same })
  end

  test "PRIMARY_DATABASE_URL is refused too, because Rails applies it to the primary database" do
    refused("test", BOTH.merge("PRIMARY_DATABASE_URL" => DEV))
  end

  test "an omitted port means the default port" do
    refused("test", { "DEV_DATABASE_URL" => DEV, "TEST_DATABASE_URL" => DEV.sub(":5432", "") })
  end

  test "a URL that cannot be read is refused without echoing it" do
    broken = "postgresql://u:p w@db.example.invalid/lets_auction_test_a"
    error = refused("test", { "DEV_DATABASE_URL" => DEV, "TEST_DATABASE_URL" => broken })
    assert_no_match(/postgresql:|p w/, error.message)
    assert_nil error.cause
  end

  test "the error never contains a URL" do
    error = refused("test", BOTH.merge("DATABASE_URL" => DEV))
    assert_no_match(/postgresql:|u:p/, error.message)
  end

  test "production is not checked" do
    allowed("production", {})
  end
end
