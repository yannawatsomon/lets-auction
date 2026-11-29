# An admin's decision on an item (docs/specs/2026-11-29-rights-and-item-review-design.md): who may
# decide, on what, and what a decision writes.
require "test_helper"

class Selling::ItemReviewsTest < ActiveSupport::TestCase
  PENDING = 201
  INFO_REQUESTED = 202
  APPROVED = 203

  def decide(decision, id: PENDING, admin: user(1), note: nil, lock_version: Item.find_by(id:)&.lock_version)
    Selling::ItemReviews.decide!(id, admin:, decision:, note:, lock_version:)
  end

  # The block is refused with a Thai message.
  def assert_refused(message, &)
    error = assert_raises(Selling::ItemReviews::Error, &)
    assert_match message, error.message
  end

  def assert_untouched
    assert_no_difference [ "ItemReview.count", "AuditLog.count" ] do
      yield
    end
    assert item(PENDING).pending_review?
  end

  test "approving moves the item, records who and writes an audit row" do
    review = decide("approved", note: "ไม่ต้องเก็บ")
    assert item(PENDING).approved?
    assert_equal [ PENDING, 1, "approved", nil ], review.reload.values_at(:item_id, :admin_id, :decision, :note)
    audit = AuditLog.find_by!(action: "item.approved")
    assert_equal [ "Item", PENDING, 1, review.id ], [ audit.entity_type, audit.entity_id, audit.actor_id, audit.data["item_review_id"] ]
  end

  test "rejecting and asking for more need a note of at most 1000 characters" do
    %w[rejected info_requested].each do |decision|
      assert_untouched do
        [ nil, "", "  " ].each { |note| assert_refused("เหตุผล") { decide(decision, note:) } }
        assert_refused("1000") { decide(decision, note: "ก" * 1001) }
      end
    end

    review = decide("info_requested", note: " ขอรูปด้านหลัง ")
    assert item(PENDING).info_requested?
    assert_equal "ขอรูปด้านหลัง", review.note
    assert AuditLog.exists?(action: "item.info_requested", entity_id: PENDING)

    item(PENDING).transition!(:pending_review)
    decide("rejected", note: "ก" * 1000)
    assert item(PENDING).rejected?
    assert AuditLog.exists?(action: "item.rejected", entity_id: PENDING)
    assert_equal %w[info_requested rejected], item(PENDING).reviews.order(:id).map(&:decision)
    assert_equal "rejected", item(PENDING).latest_review.decision
  end

  test "a note counts a line break once and drops null bytes" do
    typed = "#{"#{"ก" * 99}\n" * 9}#{"ก" * 100}"
    assert_equal typed, decide("rejected", note: typed.gsub("\n", "\r\n") + "\u0000").note
  end

  test "only an item waiting for review is decided" do
    [ INFO_REQUESTED, APPROVED, 101 ].each do |id|
      assert_no_difference("ItemReview.count") { assert_refused("ไม่ได้รอตรวจ") { decide("approved", id:) } }
    end
    decide("approved")
    assert_refused("ไม่ได้รอตรวจ") { decide("rejected", note: "ก", admin: user(2)) }
    assert item(PENDING).approved?
  end

  test "a decision from a page opened before the seller's edit is refused" do
    seen = item(PENDING).lock_version
    item(PENDING).revise!(min_price_cents: 1)
    assert_untouched { assert_refused("ถูกแก้ไข") { decide("approved", lock_version: seen) } }
    decide("approved", lock_version: seen + 1)
    assert item(PENDING).approved?
  end

  test "a missing or garbled lock_version is refused" do
    assert_untouched do
      [ nil, "", "abc", "1.5", "0x0", [ "0" ], -1 ].each do |version|
        assert_refused("ถูกแก้ไข") { decide("approved", lock_version: version) }
      end
    end
    decide("approved", lock_version: item(PENDING).lock_version.to_s)
    assert item(PENDING).approved?
  end

  test "only an admin decides; an unknown decision or item is refused" do
    assert_untouched do
      [ user(11), user(21), nil ].each { |person| assert_refused("แอดมิน") { decide("approved", admin: person) } }
      [ "withdrawn", "in_auction", "sold", "pending_review", "", nil, [ "approved" ] ].each do |decision|
        assert_refused("ไม่รู้จัก") { decide(decision, note: "ก") }
      end
      [ 0, "abc", nil ].each { |id| assert_refused("ไม่พบ") { decide("approved", id:, lock_version: 0) } }
    end
  end

  test "reviews are never changed or deleted" do
    review = decide("rejected", note: "ก")
    assert_raises(ItemReview::AppendOnly, ActiveRecord::ReadOnlyRecord) { review.update!(note: "ข") }
    assert_raises(ItemReview::AppendOnly, ActiveRecord::ReadOnlyRecord) { review.destroy! }
    assert_equal "ก", ItemReview.find(review.id).note
  end

  test "an approved item of a seller without the right is offered to no auction" do
    user(11).update!(selling_right_at: nil)
    decide("approved")
    assert_not_includes AuctionItems.approved.map(&:id), PENDING
  end

  test "the waiting queue holds pending items, longest waiting first" do
    item(108).update_columns(updated_at: 1.day.ago)
    item(PENDING).update_columns(updated_at: 2.days.ago)
    assert_equal [ PENDING, 108 ], Selling::ItemReviews.waiting.map(&:id)
    assert_equal 2, Selling::ItemReviews.waiting_count
  end
end
