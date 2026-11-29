# The one look of the pages outside the catalog (docs/decision/product-catalog.md): the navy site
# bar whose brand leads home, the category drawing wherever an item photo is missing, and page
# texts without long dashes.
require "test_helper"

class SiteLookTest < ActionDispatch::IntegrationTest
  ADMIN = 1
  SELLER = 12
  BUYER = 21

  setup do
    @item = item(203)
    @auction = new_auction
    @lot = @auction.add_item!(@item)
    @auction.schedule!
    @draft = new_auction
    @draft.add_item!(item(101))
  end

  def new_auction
    Auction.create!(title: "งาน", auction_type: "sealed_first_price", starts_at: 1.hour.from_now,
      ends_at: 1.day.from_now, created_by_id: ADMIN)
  end

  def drawing(item) = "svg.catalog-art[data-art='#{CatalogHelper::ART_KEYS.fetch(item.category, 'vase')}']"

  # Every page outside the catalog, by who opens it.
  def pages
    {
      nil => [ bidding_auctions_path, bidding_auction_path(@auction), bidding_lot_path(@lot),
        new_accounts_session_path, new_accounts_registration_path, payment_path ],
      BUYER => [ bidding_bids_path, bidding_invitations_path, accounts_rights_path, accounts_identity_path ],
      SELLER => [ selling_root_path, new_selling_item_path ],
      ADMIN => [ admin_bidding_auctions_path, new_admin_bidding_auction_path, admin_bidding_auction_path(@draft),
        admin_selling_items_path, admin_selling_item_path(item(108)), admin_accounts_right_requests_path ]
    }
  end

  def each_page
    pages.each do |id, paths|
      sign_out
      login(id) if id
      paths.each do |path|
        get path
        assert_response :success, path
        yield path
      end
    end
  end

  test "every page outside the catalog has the site bar with the brand leading home" do
    each_page do |path|
      # The admin pages' brand leads to the admin home instead of the public one.
      home = path.start_with?("/admin") ? admin_bidding_auctions_path : root_path
      assert_select "header.site-bar a.site-bar__brand[href=?]", home, { text: /Lets Auction/ }, path
    end
  end

  test "page texts carry no long dashes" do
    each_page do |path|
      text = css_select("title, body").map(&:text).join(" ")
      assert_no_match(/[—–]/, text, path)
    end
  end

  test "the auction list, the auction and the lot draw the item's category" do
    get bidding_auctions_path
    assert_select ".bidding-cover__img #{drawing(@item)}"

    get bidding_auction_path(@auction)
    assert_select ".bidding-pick__thumb #{drawing(@item)}"

    get bidding_lot_path(@lot)
    assert_select ".bidding-lot__media #{drawing(@item)}"
    assert_select ".bidding-lot__media", /ภาพประกอบ ยังไม่มีรูปสินค้า/
  end

  test "the admin's lots and approved items show their drawings" do
    login(ADMIN)
    get admin_bidding_auction_path(@draft)
    assert_select ".bidding-pick__thumb #{drawing(item(101))}"
    assert_select ".bidding-pick__thumb svg.catalog-art", minimum: 2
  end

  test "the sample payment page draws a ring, captioned as an illustration" do
    get payment_path
    assert_select ".payment-item-image svg.catalog-art[data-art='ring']"
    assert_select ".payment-item-image", /ภาพประกอบ/
  end
end
