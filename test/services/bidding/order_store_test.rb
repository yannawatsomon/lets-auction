# Winners' orders and disqualifications as rows (docs/plans/2026-11-29-orders-table.md): they
# last, the database keeps one open order per lot, and an order closes once.
require "test_helper"

class Bidding::OrderStoreTest < ActiveSupport::TestCase
  include ActiveJob::TestHelper

  setup do
    @auction = Auction.create!(title: "S", auction_type: "sealed_first_price", starts_at: 1.hour.from_now,
      ends_at: 1.day.from_now, created_by_id: 1)
    @item = item(203)
    @lot = @auction.add_item!(@item)
    @auction.schedule!
    at = (@auction.starts_at + 1.minute).change(usec: 0)
    { 21 => 2, 22 => 1 }.each do |id, extra|
      AuctionParticipant.register!(auction: @auction, user: user(id))
      Bidding::PlaceSealedBid.call(lot: @lot, user: user(id),
        amount_text: Baht.format(@lot.min_price_cents + extra * 10_000), idempotency_key: "k#{id}", now: at)
    end
    Bidding::CloseAuction.call(auction: @auction, now: @auction.ends_at)
    @now = (@auction.ends_at + 1.hour).change(usec: 0)
  end

  def approve! = Bidding::Results.approve!(auction: @auction, admin: user(1), now: @now).sole

  def row_for(buyer_id, **attributes)
    Order.create!({ lot: @lot, buyer_id:, seller_id: @item.seller_id, amount_cents: 100, rank: 9,
      offered_at: @now, payment_due_at: @now + 1.hour, status: "awaiting_payment" }.merge(attributes))
  end

  test "an offer is a row with the buyer, the seller, the amount and the deadline" do
    offer = approve!
    row = Order.sole
    assert_equal [ offer.id, @lot.id, 21, @item.seller_id, @lot.min_price_cents + 20_000, 1, "awaiting_payment" ],
      row.values_at(:id, :lot_id, :buyer_id, :seller_id, :amount_cents, :rank, :status)
    assert_equal @now + 48.hours, row.payment_due_at
    assert_nil row.closed_at
    assert_equal [ row ], Bidding::OrderStore.for_lot(@lot.id)
    assert_equal row, Bidding::OrderStore.current_for_lot(@lot.id)
    assert_equal [ row ], Bidding::OrderStore.for_buyer(21)
    assert_nil Bidding::OrderStore.find("abc")
  end

  test "the database allows one open or paid order per lot, and one order per bidder" do
    approve!
    [ -> { row_for(22) }, -> { row_for(22, status: "paid", closed_at: @now) },
      -> { row_for(21, status: "expired", closed_at: @now) } ].each do |second|
      assert_raises(ActiveRecord::RecordNotUnique) { Order.transaction(requires_new: true) { second.call } }
    end
    row_for(22, status: "declined", closed_at: @now)
  end

  test "offering a lot that already has an open offer makes nothing" do
    approve!
    assert_nil Bidding::OrderStore.offer_next!(@lot, now: @now)
    assert_equal 1, Order.count
  end

  test "an order closes once, and only into a known status" do
    offer = approve!
    closed = Bidding::OrderStore.close!(offer.id, "declined", now: @now)
    assert_equal [ "declined", @now ], [ closed.status, closed.closed_at ]
    assert_nil Bidding::OrderStore.close!(offer.id, "paid", now: @now)
    assert_equal "declined", Order.find(offer.id).status
    assert_raises(ArgumentError) { Bidding::OrderStore.close!(offer.id, "awaiting_payment", now: @now) }
    assert_nil Bidding::OrderStore.close!("abc", "paid", now: @now)
  end

  test "a disqualification is a row, replaced when given again, and honoured at approval" do
    Bidding::Results.disqualify!(lot: @lot, user_id: 21, reason: "ก", admin: user(1))
    Bidding::Results.disqualify!(lot: @lot, user_id: 21, reason: "ข", admin: user(1))
    assert_equal [ [ @lot.id, 21, "ข" ] ], LotDisqualification.pluck(:lot_id, :user_id, :reason)
    assert_equal({ 21 => "ข" }, Bidding::OrderStore.disqualified(@lot.id))
    assert_equal 22, approve!.buyer_id
  end

  test "if the next rank can't be offered, the earlier order stays open" do
    offer = approve!
    original = Bidding::OrderStore.method(:offer_next!)
    Bidding::OrderStore.define_singleton_method(:offer_next!) { |*, **| raise "boom" }
    assert_raises(RuntimeError) { Bidding::Results.decline!(order_id: offer.id, buyer: user(21), now: @now) }
    assert Order.find(offer.id).awaiting_payment?
    assert_not AuditLog.exists?(action: "order.declined")
  ensure
    Bidding::OrderStore.define_singleton_method(:offer_next!, original) if original
  end
end
