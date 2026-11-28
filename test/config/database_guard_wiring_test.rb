# Proves Rails stops at the database guard before a destructive database command connects
# (config/initializers/database_guard.rb). Spawns real commands against a host that cannot
# resolve, so nothing can be touched even if the guard is missing.
require "test_helper"
require "open3"

class DatabaseGuardWiringTest < ActiveSupport::TestCase
  BASE = "postgresql://u:p@db.example.invalid:5432".freeze

  def run_rails(command, dev:)
    env = { "RAILS_ENV" => "development", "DATABASE_URL" => nil, "PRIMARY_DATABASE_URL" => nil,
            "DEV_DATABASE_URL" => "#{BASE}/#{dev}", "TEST_DATABASE_URL" => "#{BASE}/lets_auction_test_a" }
    Open3.capture2e(env, Rails.root.join("bin/rails").to_s, command, chdir: Rails.root.to_s)
  end

  %w[db:drop db:create].each do |command|
    test "#{command} on the live database name is refused before connecting" do
      output, status = run_rails(command, dev: "railway")

      assert_not status.success?
      assert_match(/DEV_DATABASE_URL must name/, output)
      assert_no_match(/could not translate host name/, output)
    end
  end
end
