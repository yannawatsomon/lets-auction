# How config/database.yml builds the production URLs: one APP_DATABASE_URL, with Solid Cache, Queue
# and Cable in databases beside it (docs/decision/deployment.md). Nothing connects.
require "test_helper"

class DatabaseConfigTest < ActiveSupport::TestCase
  APP = "postgresql://u:p%40ss@db.example.invalid:5432/railway".freeze

  def production(app_url)
    was = ENV["APP_DATABASE_URL"]
    ENV["APP_DATABASE_URL"] = app_url
    ActiveSupport::ConfigurationFile.parse(Rails.root.join("config/database.yml")).fetch("production")
  ensure
    ENV["APP_DATABASE_URL"] = was
  end

  test "cache, queue and cable are databases beside APP_DATABASE_URL on the same server" do
    urls = production(APP).transform_values { _1["url"] }

    assert_equal APP, urls.fetch("primary")
    %w[cache queue cable].each do |name|
      assert_equal APP.sub("/railway", "/lets_auction_#{name}"), urls.fetch(name)
    end
  end

  test "without APP_DATABASE_URL no production database gets a URL" do
    assert production(nil).values.all? { _1["url"].blank? }
  end
end
