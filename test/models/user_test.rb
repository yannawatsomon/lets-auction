# An account (docs/specs/2026-11-28-foundation-design.md, PR 2): how an email is stored, which
# timestamps answer which rights it holds, and what a password change does to open sessions.
require "test_helper"

class UserTest < ActiveSupport::TestCase
  def build_user(**attributes)
    User.new({ email: "p@example.test", display_name: "ผู้ใช้", password: TEST_PASSWORD }.merge(attributes))
  end

  test "email is trimmed, lowercased and unique" do
    u = User.create!(email: "  New@Example.TEST ", display_name: " ก ", password: TEST_PASSWORD)
    assert_equal [ "new@example.test", "ก" ], [ u.email, u.display_name ]
    assert_not User.new(email: "NEW@example.test", display_name: "ข", password: TEST_PASSWORD).valid?
  end

  test "email must look like an email and a display name is at most 60 characters" do
    assert_not build_user(email: "not-an-email").valid?
    assert_not build_user(email: "").valid?
    assert_not build_user(display_name: " ").valid?
    assert_not build_user(display_name: "ก" * 61).valid?
    assert build_user(display_name: "ก" * 60).valid?
  end

  test "timestamps answer bidding_right? and selling_right?" do
    u = build_user
    assert_equal [ false, false, false ], [ u.admin?, u.bidding_right?, u.selling_right? ]
    u.bidding_right_at = Time.current
    assert_equal [ true, false ], [ u.bidding_right?, u.selling_right? ]
    u.selling_right_at = Time.current
    assert_equal [ true, true ], [ u.bidding_right?, u.selling_right? ], "one account may hold both rights"
    assert u.valid?
  end

  test "an admin holds no rights" do
    assert_not build_user(admin: true, bidding_right_at: Time.current).valid?
    assert_not build_user(admin: true, selling_right_at: Time.current).valid?

    buyer = build_user(bidding_right_at: Time.current).tap(&:save!)
    # The database refuses it too, for a console edit that skips validations. A failed statement
    # aborts the whole PostgreSQL transaction, so this one gets a savepoint.
    assert_raises(ActiveRecord::StatementInvalid) do
      User.transaction(requires_new: true) { buyer.update_columns(admin: true) }
    end
  end

  test "password is 8 characters to 72 bytes" do
    assert_not build_user(password: "a" * 7).valid?
    assert_not build_user(password: "ก" * 25).valid?, "25 Thai characters are 75 bytes"
    assert_not build_user(password: "").valid?
    assert build_user(password: "a" * 8).valid?
    assert build_user(password: "ก" * 24).valid?
  end

  test "changing the password ends every session" do
    u = build_user.tap(&:save!)
    2.times { u.sessions.create! }
    u.update!(display_name: "ชื่อใหม่")
    assert_equal 2, u.sessions.count
    u.update!(password: "#{TEST_PASSWORD}-new")
    assert_equal 0, u.sessions.count
  end
end
