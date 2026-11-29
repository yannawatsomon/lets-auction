# The mock identity step on an account (docs/specs/2026-11-29-rights-and-item-review-design.md):
# a name and a Thai mobile number verify it at once.
require "test_helper"

class UserIdentityTest < ActiveSupport::TestCase
  def newcomer = User.create!(email: "new@example.test", display_name: "ผู้ใช้ใหม่", password: TEST_PASSWORD)

  test "saving a name and a Thai mobile verifies at once" do
    account = newcomer
    assert_not account.identity_verified?
    assert account.verify_identity(full_name: "  สมชาย ใจดี ", phone: "081-234-5678")
    account.reload
    assert_equal [ "สมชาย ใจดี", "+66812345678" ], [ account.full_name, account.phone ]
    assert account.identity_verified?
  end

  test "a later edit keeps the first verification time" do
    account = newcomer
    first = Time.zone.local(2026, 1, 2, 3, 4, 5)
    account.verify_identity(full_name: "ก", phone: "0812345678", now: first)
    assert account.verify_identity(full_name: "ข", phone: "0912345678", now: first + 1.day)
    account.reload
    assert_equal [ "ข", "+66912345678", first ], [ account.full_name, account.phone, account.identity_verified_at ]
  end

  test "a missing or long name, or a bad phone, saves nothing" do
    account = newcomer
    [ [ "", "0812345678", :full_name ], [ "   ", "0812345678", :full_name ], [ nil, "0812345678", :full_name ],
      [ "ก" * 101, "0812345678", :full_name ], [ "ก", "021234567", :phone ], [ "ก", nil, :phone ] ].each do |name, phone, field|
      assert_not account.verify_identity(full_name: name, phone:), [ name, phone ].inspect
      assert account.errors[field].any?, "#{field} for #{[ name, phone ].inspect}"
      assert_equal [ nil, nil, nil ], account.reload.values_at(:full_name, :phone, :identity_verified_at)
    end
    assert account.verify_identity(full_name: "ก" * 100, phone: "+66 81 234 5678")
  end

  test "a refused edit leaves a verified account as it was" do
    account = newcomer
    account.verify_identity(full_name: "ก", phone: "0812345678")
    assert_not account.verify_identity(full_name: "", phone: "0812345678")
    assert_equal "ก", account.reload.full_name
  end

  test "a null byte is dropped, not stored" do
    account = newcomer
    assert account.verify_identity(full_name: "สม\u0000ชาย", phone: "08123\u000045678")
    assert_equal [ "สมชาย", "+66812345678" ], [ account.reload.full_name, account.phone ]
  end

  test "an account saves as before without any identity" do
    assert newcomer.update(display_name: "เปลี่ยนชื่อ")
    assert user(21).update(bidding_right_at: nil)
  end

  # A console edit that skips validations can't mark an account verified with nothing to show.
  test "the database refuses a verified account without a name and phone" do
    account = newcomer
    assert_raises(ActiveRecord::CheckViolation) do
      User.transaction(requires_new: true) { account.update_columns(identity_verified_at: Time.current) }
    end
  end
end
