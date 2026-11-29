# How long a login lasts (docs/plans/2026-11-29-accounts-login.md: 14 days).
require "test_helper"

class SessionTest < ActiveSupport::TestCase
  test "a session older than 14 days is expired" do
    session = User.find(23).sessions.create!
    travel 14.days - 1.minute
    assert_includes Session.active, session
    assert_not_includes Session.expired, session
    travel 1.minute + 1.second
    assert_not_includes Session.active, session
    assert_includes Session.expired, session
  end
end
