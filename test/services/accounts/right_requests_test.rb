# Asking for the bidding or selling right and deciding on it
# (docs/specs/2026-11-29-rights-and-item-review-design.md): who may ask, who may decide and what a
# decision writes.
require "test_helper"

class Accounts::RightRequestsTest < ActiveSupport::TestCase
  def newcomer(email = "new@example.test")
    User.create!(email:, display_name: "ผู้ใช้ใหม่", password: TEST_PASSWORD)
  end

  def asker
    @asker ||= newcomer.tap { |account| account.verify_identity(full_name: "ผู้ขอ", phone: "0812345678") }
  end

  def submit(kind = "bidding", user: asker, **options) = Accounts::RightRequests.submit!(user:, kind:, **options)
  def approve(request, admin: user(1)) = Accounts::RightRequests.approve!(request.id, admin:)
  def reject(request, reason: "หลักฐานไม่พอ", admin: user(1)) = Accounts::RightRequests.reject!(request.id, admin:, reason:)

  # The block is refused with a Thai message.
  def assert_refused(message, &)
    error = assert_raises(Accounts::RightRequests::Error, &)
    assert_match message, error.message
  end

  test "a verified user asks for a right and it waits" do
    request = submit(note: "  มีบัญชีเงินฝาก ")
    assert_equal [ asker.id, "bidding", "pending", "มีบัญชีเงินฝาก" ], request.values_at(:user_id, :kind, :status, :note)
    assert_nil request.decided_at
    assert_not asker.reload.bidding_right?
  end

  test "refused: unverified, admin, unknown kind, right already held, note over 1000" do
    assert_no_difference "RightRequest.count" do
      assert_refused("ยืนยันตัวตน") { submit(user: newcomer("unverified@example.test")) }
      assert_refused("แอดมิน") { submit(user: user(1)) }
      [ "admin", "", nil, [ "bidding" ] ].each { |kind| assert_refused("ไม่รู้จัก") { submit(kind) } }
      assert_refused("มีสิทธิ์นี้อยู่แล้ว") { submit("bidding", user: user(21)) }
      assert_refused("1000") { submit(note: "ก" * 1001) }
    end
    assert submit(note: "ก" * 1000).pending?
  end

  test "one waiting request per user and right" do
    submit
    assert_no_difference("RightRequest.count") { assert_refused("รอตรวจ") { submit } }
    assert submit("selling").pending?, "the other right is a request of its own"
  end

  # The caller's copy of the account may be old: the rules are judged on the row as it is now.
  test "a right granted since the page was loaded refuses the request" do
    stale = User.find(asker.id)
    asker.update!(bidding_right_at: Time.current)
    assert_refused("มีสิทธิ์นี้อยู่แล้ว") { submit(user: stale) }
  end

  test "approval grants the right, names the admin and writes both audit rows" do
    request = submit
    approve(request)
    request.reload
    assert_equal [ "approved", 1 ], [ request.status, request.decided_by_id ]
    assert request.decided_at
    assert asker.reload.bidding_right?
    assert_not asker.selling_right?

    granted = AuditLog.find_by!(action: "user.bidding_right_granted")
    assert_equal [ "User", asker.id, 1 ], [ granted.entity_type, granted.entity_id, granted.actor_id ]
    assert_equal request.id, granted.data["right_request_id"]
    decided = AuditLog.find_by!(action: "right_request.approved")
    assert_equal [ "RightRequest", request.id, 1 ], [ decided.entity_type, decided.entity_id, decided.actor_id ]
  end

  test "approving a selling request grants the selling right" do
    approve(submit("selling"))
    assert_equal [ false, true ], [ asker.reload.bidding_right?, asker.selling_right? ]
    assert AuditLog.exists?(action: "user.selling_right_granted", entity_id: asker.id)
  end

  test "approving someone who already holds the right keeps the grant time" do
    request = submit
    held_since = Time.zone.local(2026, 1, 1)
    asker.update!(bidding_right_at: held_since)
    approve(request)
    assert_equal held_since, asker.reload.bidding_right_at
    assert_equal "approved", request.reload.status
    assert_not AuditLog.exists?(action: "user.bidding_right_granted")
    assert AuditLog.exists?(action: "right_request.approved", entity_id: request.id)
  end

  test "rejection needs a reason of at most 500 characters and grants nothing" do
    request = submit
    [ nil, "", "   " ].each { |reason| assert_refused("เหตุผล") { reject(request, reason:) } }
    assert_refused("500") { reject(request, reason: "ก" * 501) }
    assert request.reload.pending?

    reject(request, reason: " หลักฐานไม่พอ ")
    request.reload
    assert_equal [ "rejected", "หลักฐานไม่พอ", 1 ], [ request.status, request.reason, request.decided_by_id ]
    assert_not asker.reload.bidding_right?
    assert AuditLog.exists?(action: "right_request.rejected", entity_id: request.id, actor_id: 1)
  end

  test "a null byte in a note or a reason is dropped, not a database error" do
    request = submit(note: "ก\u0000ข")
    assert_equal "กข", request.reload.note
    reject(request, reason: "ค\u0000ง")
    assert_equal "คง", request.reload.reason
  end

  # A form counts a line break once against maxlength and sends it as two characters.
  test "a line break counts once, as the form counts it" do
    typed = "#{"#{"ก" * 99}\n" * 9}#{"ก" * 100}"
    assert_equal 1000, typed.length
    assert_equal typed, submit(note: typed.gsub("\n", "\r\n")).reload.note
  end

  test "after a rejection the user may ask again" do
    reject(submit)
    assert submit.pending?
    assert_equal 2, asker.right_requests.count
  end

  test "a decided request can't be decided again" do
    approved = submit
    approve(approved)
    rejected = submit("selling")
    reject(rejected)
    assert_no_difference "AuditLog.count" do
      [ approved, rejected ].each do |request|
        assert_refused("ตัดสินไปแล้ว") { approve(request, admin: user(2)) }
        assert_refused("ตัดสินไปแล้ว") { reject(request, admin: user(2)) }
      end
    end
    assert_not asker.reload.selling_right?
  end

  test "a request that doesn't exist is refused" do
    assert_refused("ไม่พบ") { Accounts::RightRequests.approve!(0, admin: user(1)) }
    assert_refused("ไม่พบ") { Accounts::RightRequests.reject!("abc", admin: user(1), reason: "ก") }
  end

  test "only an admin decides" do
    request = submit
    [ user(21), asker, nil ].each do |person|
      assert_refused("แอดมิน") { approve(request, admin: person) }
      assert_refused("แอดมิน") { reject(request, admin: person) }
    end
    assert request.reload.pending?
  end

  test "approving an account that became admin is refused and changes nothing" do
    request = submit
    asker.update!(admin: true)
    assert_no_difference("AuditLog.count") { assert_refused("แอดมิน") { approve(request) } }
    assert request.reload.pending?
    assert_not asker.reload.bidding_right?
  end

  test "an account with a request can't be deleted" do
    submit
    assert_raises(ActiveRecord::InvalidForeignKey) { User.transaction(requires_new: true) { asker.destroy } }
  end
end
