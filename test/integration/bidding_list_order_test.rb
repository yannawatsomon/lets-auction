# PostgreSQL returns rows with equal sort keys in any order, so a paged list needs a final id
# sort key or it repeats and skips rows. Covers the buyer auction list.
require "test_helper"

class BiddingListOrderTest < ActionDispatch::IntegrationTest
  setup do
    OnboardingStore.reset!
    BuyerStanding.reset!
  end

  teardown { BuyerStanding.reset! }

  def auction(title, id:, starts_at:)
    a = Auction.create!(id:, title:, auction_type: "sealed_first_price", starts_at:, ends_at: starts_at + 1.day,
                        created_by_id: 1)
    busy = AuctionLot.where(status: AuctionLot::OPEN_STATUSES).pluck(:item_id)
    item = MockData.approved_items.reject { |i| busy.include?(i.id) }.min_by(&:min_price_cents)
    a.add_item!(item, bid_increment_cents: nil)
    a.schedule!
    a
  end

  test "auctions starting at the same time are listed by id, however the database holds them" do
    starts_at = 1.day.from_now.change(usec: 0)
    # The higher id is stored first, so a list with no id sort key tends to show it first.
    auction("รอบที่สอง", id: 9002, starts_at:)
    auction("รอบที่หนึ่ง", id: 9001, starts_at:)
    post mock_session_path(user_id: 21)
    get bidding_auctions_path

    assert_response :success
    assert_operator response.body.index("รอบที่หนึ่ง"), :<, response.body.index("รอบที่สอง")
  end
end
