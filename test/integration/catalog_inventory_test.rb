# What the public catalog lists (docs/plans/2026-11-29-catalog-real-auctions.md): the lots of real
# auctions, to the people who may see them, and nothing about bids or sellers.
require "test_helper"

class CatalogInventoryTest < ActionDispatch::IntegrationTest
  def auction(type: "sealed_first_price", schedule: true, item: nil)
    held = AuctionLot.where(status: AuctionLot::OPEN_STATUSES).pluck(:item_id)
    item ||= approved_items.reject { |i| held.include?(i.id) }
      .then { |free| type == "english" ? free.max_by(&:min_price_cents) : free.min_by(&:min_price_cents) }
    made = Auction.create!(title: "งานแคตตาล็อก", auction_type: type, starts_at: 1.day.from_now,
      ends_at: 2.days.from_now, created_by_id: 1)
    lot = made.add_item!(item, bid_increment_cents: (type == "english" ? 1_000_000 : nil))
    made.schedule! if schedule
    [ made, lot, item ]
  end

  def card_links = css_select("article.catalog-card h3 a").map { |a| a["href"] }.uniq

  test "a scheduled lot appears on the home page and the list, linking to its lot page" do
    _, lot, item = auction
    [ root_path, catalog_path ].each do |page|
      get page
      assert_response :success
      assert_equal [ bidding_lot_path(lot) ], card_links, page
      assert_select "article.catalog-card h3", item.title
      assert_select "article.catalog-card dialog", count: 0
      assert_select "article.catalog-card img", count: 0
    end
  end

  test "drafts and cancelled auctions don't appear, even to an admin" do
    auction(schedule: false)
    cancelled, = auction
    cancelled.cancel!(reason: "ทดสอบ")
    [ nil, 21, 1 ].each do |viewer|
      sign_out
      login(viewer) if viewer
      get root_path
      assert_select "article.catalog-card", count: 0
    end
  end

  test "english lots appear only to invited bidders and admins" do
    made, lot, = auction(type: "english")
    invited = AuctionParticipant.invite!(auction: made, user: user(21), admin: user(1))
    { nil => false, 22 => false, 21 => true, 1 => true }.each do |viewer, sees|
      sign_out
      login(viewer) if viewer
      get root_path
      assert_equal (sees ? [ bidding_lot_path(lot) ] : []), card_links, "viewer #{viewer.inspect}"
    end

    invited.update!(status: "revoked", revoked_at: Time.current, revoked_by_id: 1)
    login 21
    get root_path
    assert_empty card_links
  end

  test "with no auction the pages render empty, with no sample banner" do
    [ root_path, catalog_path ].each do |page|
      get page
      assert_response :success
      assert_select "article.catalog-card", count: 0
      assert_select ".catalog-notice", count: 0
      assert_no_match(/ตัวอย่างชั่วคราว|DEMO INTERFACE/, response.body)
    end
  end

  test "nothing about bids or the seller is on the page" do
    item = approved_items.min_by(&:min_price_cents)
    item.update_columns(contact_channel: "line:secret-id")
    made, lot, = auction(item:)
    made.update_columns(status: "live", starts_at: 1.hour.ago, ends_at: 1.hour.from_now)
    Bid.create!(lot:, user_id: 21, amount: 1_234_567_00, idempotency_key: "k")

    get root_path
    assert_equal [ bidding_lot_path(lot) ], card_links
    [ "line:secret-id", "1,234,567", item.seller.display_name, item.seller.email ].each do |secret|
      assert_not_includes response.body, secret
    end
  end
end
