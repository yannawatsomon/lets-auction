# Shared setup for every test: boots the app in the test environment, loads the fixtures and
# holds the helpers tests share.
ENV["RAILS_ENV"] ||= "test"
require_relative "../config/environment"
require "rails/test_help"
require_relative "test_helpers/session_test_helper"
require_relative "support/catalog_demo_lots"

# The password of every sample account in tests, made up per run so none is written in this public
# repo. Defined before the fixtures load (test/fixtures/users.yml hashes it).
TEST_PASSWORD = SecureRandom.base58(16)

module ActiveSupport
  class TestCase
    # Run tests in parallel with specified workers
    parallelize(workers: :number_of_processors)

    # Setup all fixtures in test/fixtures/*.yml for all tests in alphabetical order.
    fixtures :all

    # The sample account with this id (db/sample_users.yml, loaded by the fixtures).
    def user(id) = User.find(id)

    # The sample item with this id, and the ones that can go into an auction (db/sample_items.yml,
    # loaded by the fixtures).
    def item(id) = Item.find(id)
    def approved_items = Item.approved.order(:id).to_a
  end
end
