# The home page stage and the catalog header (docs/plans/2026-11-29-home-stage.md). What the
# highlights select is tested in catalog_highlights_test.rb.
require "test_helper"

class CatalogStageTest < ActionDispatch::IntegrationTest
  include UsesCatalogDemoLots

  test "the stage shows each highlighted lot with its drawing and a countdown to its close" do
    get root_path
    assert_response :success
    assert_select "h1", "สินค้าประมูล"
    assert_select ".catalog-highlights article.catalog-stage__slide", count: 5
    assert_select "article.catalog-stage__slide svg.catalog-art", count: 5

    lots = CatalogDemoLots.call(now: Time.current).index_by(&:id)
    css_select("article.catalog-stage__slide").each do |slide|
      lot = lots.fetch(slide["data-lot"].to_i)
      countdown = css_select(slide, "[data-controller='bidding-countdown']").sole
      assert_equal lot.ends_at.iso8601, countdown["data-bidding-countdown-deadline-value"]
      assert countdown["data-bidding-countdown-server-time-value"]
      # The 30-second refresh moves lots on; a full reload would drop what the visitor is doing.
      assert_equal "false", countdown["data-bidding-countdown-reload-value"]
    end
  end

  test "each thumbnail chooses the slide of its lot, the first one chosen at the start" do
    get root_path
    slides = css_select("article.catalog-stage__slide").map { |slide| slide["data-lot"] }
    thumbs = css_select("button[data-action='catalog-carousel#select']")
    assert_equal slides, thumbs.map { |thumb| thumb["data-lot"] }
    assert_equal [ "true", "false", "false", "false", "false" ], thumbs.map { |thumb| thumb["aria-pressed"] }
  end

  test "the stage and the lists refresh as separate regions, leaving the filters alone" do
    [ {}, { from: "invalid" } ].each do |params|
      get root_path, params: params
      assert_select "[data-catalog-refresh-target='results']", count: 2
      assert_select "[data-catalog-refresh-target='results'] form", count: 0
    end
    get catalog_path
    assert_select "[data-catalog-refresh-target='results']", count: 1
  end

  test "both catalog pages carry the site header" do
    [ root_path, catalog_path ].each do |page|
      get page
      assert_select "nav[aria-label='เมนูหลัก']" do
        assert_select "a[href=?]", bidding_auctions_path
        assert_select "a[href=?]", selling_root_path
        assert_select "a[href=?]", bidding_bids_path
      end
      assert_select ".accounts-nav a[href=?]", new_accounts_session_path
    end
  end

  test "an admin is not offered selling or their own bids" do
    login(1)
    get root_path
    assert_select "nav[aria-label='เมนูหลัก'] a[href=?]", selling_root_path, count: 0
    assert_select "nav[aria-label='เมนูหลัก'] a[href=?]", bidding_bids_path, count: 0
  end
end

# With the real inventory and no published auction, as on a new site.
class CatalogEmptyStageTest < ActionDispatch::IntegrationTest
  test "with nothing ongoing the stage says so and offers the auctions and the rights page" do
    get root_path
    assert_response :success
    assert_select ".catalog-highlights .catalog-preview__empty", text: /ยังไม่มีล็อตที่กำลังประมูล/
    assert_select ".catalog-highlights a[href=?]", bidding_auctions_path
    assert_select ".catalog-highlights a[href=?]", accounts_rights_path
    assert_select "article.catalog-stage__slide", count: 0
  end

  test "a search with no ongoing match says it is the search" do
    get root_path, params: { q: "ไม่มีของชิ้นนี้" }
    assert_select ".catalog-highlights .catalog-preview__empty", text: /ที่ตรงกับตัวกรอง/
    assert_select ".catalog-highlights a[href=?]", accounts_rights_path, count: 0
  end
end
