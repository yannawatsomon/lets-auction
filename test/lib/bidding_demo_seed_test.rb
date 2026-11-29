# bin/rails bidding:demo_seed (lib/tasks/bidding_demo.rake): it must work on a database it has
# seeded before, and the task must delete nothing when the sample data isn't ready.
require "test_helper"

class BiddingDemoSeedTest < ActiveSupport::TestCase
  setup do
    # The task's module lives in the rake file, loaded once per process.
    Rails.application.load_tasks unless defined?(BiddingDemoSeed)
    Bidding::OrderStore.reset!
  end

  def demo_auctions = Auction.where("title LIKE ?", "ตัวอย่าง:%")

  test "the demo can be seeded twice" do
    2.times { capture_io { BiddingDemoSeed.run } }

    assert_equal 4, demo_auctions.count
    assert BiddingDemoSeed.sample_accounts?, "the items it holds still count as ready"
  end

  test "the demo can be seeded again after results were approved and a bidder taken out" do
    capture_io { BiddingDemoSeed.run }
    closed = demo_auctions.find_by!(status: "awaiting_approval")
    Bidding::Results.disqualify!(lot: closed.lots.first, user_id: 23, reason: "ลอง", admin: user(1))
    Bidding::Results.approve!(auction: closed, admin: user(1))
    assert Order.exists?

    capture_io { BiddingDemoSeed.run }
    assert_equal [ 0, 0, 4 ], [ Order.count, LotDisqualification.count, demo_auctions.count ]
  end

  test "sample_accounts? is false when a sample bidder lost the right, so nothing is deleted" do
    assert BiddingDemoSeed.sample_accounts?
    user(22).update!(bidding_right_at: nil)
    assert_not BiddingDemoSeed.sample_accounts?
  end

  test "sample_accounts? is false when a sample item can't be offered" do
    item(104).update_columns(status: "withdrawn")
    assert_not BiddingDemoSeed.sample_accounts?
  end

  test "an item another auction holds isn't ready, even if the demo used it before" do
    capture_io { BiddingDemoSeed.run }
    item(103).update_columns(status: "approved")
    AuctionLot.where(item_id: 103).update_all(status: "unsold")
    mine = Auction.create!(title: "ของฉัน", auction_type: "sealed_first_price", starts_at: 1.day.from_now,
      ends_at: 2.days.from_now, created_by_id: 1)
    mine.add_item!(item(103))
    mine.schedule!

    assert_not BiddingDemoSeed.sample_accounts?
    assert item(103).in_auction?
  end
end
