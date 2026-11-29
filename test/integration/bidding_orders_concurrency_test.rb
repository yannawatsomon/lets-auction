# Two ways of closing an order arriving together, each on its own database connection (no shared
# test transaction): one wins, and the lot goes to the next rank at most once
# (docs/plans/2026-11-29-orders-table.md).
require "test_helper"

class BiddingOrdersConcurrencyTest < ActiveSupport::TestCase
  self.use_transactional_tests = false

  ROUNDS = 5

  setup { @made = [] }

  teardown do
    clear
    Item.where(id: @made).delete_all
  end

  def clear
    Order.delete_all
    LotDisqualification.delete_all
    AuditLog.delete_all
    AuctionLot.update_all(leader_bid_id: nil)
    Bid.delete_all
    AuctionParticipant.delete_all
    AuctionLot.delete_all
    Auction.delete_all
  end

  # A published auction whose lot is offered to buyer 21, with 22 next in rank.
  def offered
    item = Item.create!(seller: user(11), title: "ของประมูล", description: "ก", category: "นาฬิกา", min_price_cents: 100_000)
    item.update_columns(status: "approved")
    @made << item.id
    auction = Auction.create!(title: "C", auction_type: "sealed_first_price", starts_at: 1.hour.from_now,
      ends_at: 1.day.from_now, created_by_id: 1)
    lot = auction.add_item!(item)
    auction.schedule!
    at = (auction.starts_at + 1.minute).change(usec: 0)
    { 21 => "2,000", 22 => "1,500" }.each do |id, amount|
      AuctionParticipant.register!(auction:, user: user(id))
      Bidding::PlaceSealedBid.call(lot:, user: user(id), amount_text: amount, idempotency_key: "c#{item.id}-#{id}", now: at)
    end
    Bidding::CloseAuction.call(auction:, now: auction.ends_at)
    Bidding::Results.approve!(auction:, admin: user(1), now: auction.ends_at).sole
  end

  def answer
    yield
    :done
  rescue Bidding::Error
    :refused
  end

  # Runs each block on its own connection, all starting at once. Returns their results.
  def race(blocks)
    ready = Queue.new
    go = Queue.new
    threads = blocks.map do |block|
      Thread.new do
        ActiveRecord::Base.connection_pool.with_connection do
          ready << true
          go.pop
          block.call
        end
      end
    end
    blocks.size.times { ready.pop }
    blocks.size.times { go << true }
    threads.map(&:value)
  end

  test "a decline and an expiry at once make one next offer" do
    ROUNDS.times do |round|
      clear
      offer = offered
      late = offer.payment_due_at + 1.second
      race([ -> { answer { Bidding::Results.decline!(order_id: offer.id, buyer: user(21), now: late) } },
             -> { Bidding::Results.expire!(order_id: offer.id, now: late) } ])
      assert_not_equal "awaiting_payment", Order.find(offer.id).status, "round #{round}"
      assert_equal [ 22 ], Order.where(status: "awaiting_payment").pluck(:buyer_id), "round #{round}"
      assert_equal 1, AuditLog.where(action: "order.offered").count, "round #{round}"
    end
  end

  test "mark paid and decline at once: one wins and the item agrees" do
    ROUNDS.times do |round|
      clear
      offer = offered
      paid, declined = race([ -> { answer { Bidding::Results.mark_paid!(order_id: offer.id, admin: user(1)) } },
                              -> { answer { Bidding::Results.decline!(order_id: offer.id, buyer: user(21)) } } ])
      item = offer.lot.item.reload
      if paid == :done
        assert_equal [ :refused, "paid", "sold" ], [ declined, Order.find(offer.id).status, item.status ], "round #{round}"
        assert_equal 1, Order.count, "round #{round}"
      else
        assert_equal [ :done, "declined", "in_auction" ], [ declined, Order.find(offer.id).status, item.status ], "round #{round}"
        assert_equal [ 22 ], Order.where(status: "awaiting_payment").pluck(:buyer_id), "round #{round}"
      end
    end
  end
end
