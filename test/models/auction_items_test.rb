# Bidding reads items only through AuctionItems, which moves their status as auctions go on
# (docs/decision/product-onboarding.md, foundation design PR 4).
require "test_helper"

class AuctionItemsTest < ActiveSupport::TestCase
  setup { Bidding::OrderStore.reset! }

  def auction(*items)
    Auction.create!(title: "งาน", auction_type: "sealed_first_price", starts_at: 1.day.from_now,
      ends_at: 2.days.from_now, created_by_id: 1).tap { |a| items.each { |i| a.add_item!(i) } }
  end

  test "offers approved items from the table whose seller may sell" do
    ids = AuctionItems.approved.map(&:id)
    assert_includes ids, 203
    assert_not_includes ids, 201 # waiting for review

    user(12).update!(selling_right_at: nil)
    ids = AuctionItems.approved.map(&:id)
    assert_not_includes ids, 203
    assert_includes ids, 101
    assert_equal item(101), AuctionItems.find(101)
    assert_nil AuctionItems.find(999_999)
  end

  test "adding an item needs it to be offerable" do
    a = auction
    assert_raises(Auction::Error) { a.add_item!(item(201)) }
    user(12).update!(selling_right_at: nil)
    assert_raises(Auction::Error) { a.add_item!(item(203)) }
    assert_empty a.lots
  end

  test "scheduling moves items to in_auction; cancelling moves them back" do
    a = auction(item(101))
    assert item(101).approved?, "a draft auction doesn't lock the item yet"

    a.schedule!
    assert item(101).in_auction?

    a.cancel!(reason: "ทดสอบ")
    assert item(101).approved?
  end

  test "an item withdrawn, or whose seller lost the right, blocks scheduling" do
    withdrawn = auction(item(101))
    item(101).transition!(:withdrawn)
    error = assert_raises(Auction::Error) { withdrawn.schedule! }
    assert_match "ล็อต 1", error.message
    assert withdrawn.reload.draft?

    lost = auction(item(203))
    user(12).update!(selling_right_at: nil)
    assert_raises(Auction::Error) { lost.schedule! }
    assert lost.reload.draft?
    assert item(203).approved?
  end

  test "an item in a scheduled auction can't be withdrawn or edited" do
    auction(item(101)).schedule!

    assert_raises(Item::InvalidTransition) { item(101).transition!(:withdrawn) }
    assert_raises(Item::NotEditable) { item(101).revise!(title: "แก้ไม่ได้") }
  end

  test "an unsold lot releases its item; a paid one marks it sold" do
    unsold = auction(item(101))
    unsold.schedule!
    Bidding::CloseAuction.call(auction: unsold, now: unsold.ends_at)
    assert item(101).approved?

    paid = auction(item(102))
    paid.schedule!
    AuctionParticipant.register!(auction: paid, user: user(21))
    Bidding::PlaceSealedBid.call(lot: paid.lots.first, user: user(21), amount_text: "50,000", idempotency_key: "k",
      now: paid.starts_at)
    Bidding::CloseAuction.call(auction: paid, now: paid.ends_at)
    offers = Bidding::Results.approve!(auction: paid, admin: user(1), now: paid.ends_at)
    Bidding::Results.mark_paid!(order_id: offers.first.id, admin: user(1), now: paid.ends_at)
    assert item(102).sold?
  end
end
