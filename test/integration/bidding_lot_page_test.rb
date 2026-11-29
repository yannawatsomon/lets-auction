# The lot page as the item's public description (docs/plans/2026-11-29-catalog-real-auctions.md):
# what a visitor reads about the item, and what never shows.
require "test_helper"

class BiddingLotPageTest < ActionDispatch::IntegrationTest
  def lot_for(item)
    auction = Auction.create!(title: "งาน", auction_type: "sealed_first_price", starts_at: 1.day.from_now,
      ends_at: 2.days.from_now, created_by_id: 1)
    lot = auction.add_item!(item)
    auction.schedule!
    lot
  end

  test "a guest reads the item's description as text, with its line breaks" do
    item = approved_items.first
    item.update_columns(description: "สภาพดีมาก\nมีใบรับประกัน <script>alert(1)</script>")
    get bidding_lot_path(lot_for(item))
    assert_response :success
    shown = css_select(".bidding-description").text
    assert_equal "สภาพดีมาก\nมีใบรับประกัน <script>alert(1)</script>", shown.strip
    assert_select ".bidding-description script", count: 0
  end

  test "the page never shows the seller or the contact channel" do
    item = approved_items.first
    item.update_columns(contact_channel: "line:secret-id")
    lot = lot_for(item)
    [ nil, 21 ].each do |viewer|
      login(viewer) if viewer
      get bidding_lot_path(lot)
      assert_response :success
      [ "line:secret-id", item.seller.display_name, item.seller.email, item.seller.phone ].each do |secret|
        assert_not_includes response.body, secret
      end
    end
  end
end
