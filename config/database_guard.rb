# Stops development and test from using a database they could erase or that belongs to someone
# else (docs/specs/2026-11-28-foundation-design.md).
#
# Connects: nothing calls it yet; the PostgreSQL switch adds config/initializers/database_guard.rb.
#   It judges the URLs config/database.yml will read. Plain Ruby, loaded with require (outside
#   autoload) so it can run while Rails is still starting.
# Rules: development and test only. DATABASE_URL and PRIMARY_DATABASE_URL must be unset. Test
#   needs TEST_DATABASE_URL, development needs DEV_DATABASE_URL. A development database name
#   carries _dev and a test one _test, so neither can be the live database on the same server
#   (docs/decision/deployment.md), and the two must not be one database. Error messages never
#   contain a URL, because URLs carry passwords.
require "uri"

module DatabaseGuard
  class Unsafe < StandardError; end

  REQUIRED = { "development" => "DEV_DATABASE_URL", "test" => "TEST_DATABASE_URL" }.freeze
  # The live site's database is on the same server, so a local database name has to say what it
  # is for: the word must end the name or be followed by "_" (lets_auction_test_<handle>).
  WORDS = { "DEV_DATABASE_URL" => "_dev", "TEST_DATABASE_URL" => "_test" }.freeze
  # Rails applies these to the primary database by itself, over the URL in database.yml.
  OVERRIDES = %w[DATABASE_URL PRIMARY_DATABASE_URL].freeze
  DEFAULT_PORT = 5432

  # Raises Unsafe when env could point env_name at the wrong database; env answers [] like ENV.
  def self.check!(env_name:, env:)
    required = REQUIRED[env_name]
    return unless required

    override = OVERRIDES.find { |key| given?(env[key]) }
    refuse "#{override} is set. Rails would use it instead of #{required}; unset it." if override
    refuse "#{required} is not set. Copy .env.example to .env and fill it in." unless given?(env[required])

    places = REQUIRED.values.select { |key| given?(env[key]) }.to_h { |key| [ key, place(env, key) ] }
    places.each { |key, (_host, _port, path)| check_name(key, path) }
    return unless places.size == 2 && places.values.uniq.one?

    refuse "DEV_DATABASE_URL and TEST_DATABASE_URL name one database; tests erase theirs."
  end

  def self.check_name(key, path)
    word = WORDS.fetch(key)
    return if path.to_s.delete_prefix("/").match?(/#{word}(_|\z)/)

    refuse "#{key} must name a database such as lets_auction#{word}_<handle>; the live database is on the same server."
  end

  # What makes two URLs the same database: credentials and options don't.
  def self.place(env, key)
    uri = URI.parse(env[key])
    [ uri.host, uri.port || DEFAULT_PORT, uri.path ]
  rescue URI::Error
    refuse "#{key} is not a valid URL. Percent-encode special characters in the password."
  end

  def self.given?(value) = !value.to_s.empty?

  # cause: nil because the parser's own error quotes the whole URL.
  def self.refuse(message) = raise(Unsafe, message, cause: nil)

  private_class_method :check_name, :place, :given?, :refuse
end
