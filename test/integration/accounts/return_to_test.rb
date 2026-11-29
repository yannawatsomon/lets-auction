# A guest sent to log in comes back to where they were (docs/decision/product-direction.md), and
# never to another site.
require "test_helper"

class Accounts::ReturnToTest < ActionDispatch::IntegrationTest
  def log_in = post(accounts_session_path, params: { email: user(23).email, password: TEST_PASSWORD })

  def auction
    a = Auction.create!(title: "งาน", auction_type: "sealed_first_price", starts_at: 1.day.from_now,
      ends_at: 2.days.from_now, created_by_id: 1)
    busy = AuctionLot.where(status: AuctionLot::OPEN_STATUSES).pluck(:item_id)
    a.add_item!(MockData.approved_items.reject { |i| busy.include?(i.id) }.min_by(&:min_price_cents))
    a.schedule!
    a
  end

  test "login returns to the page the guest wanted, once" do
    get bidding_bids_path(page: 2)
    assert_redirected_to new_accounts_session_path
    follow_redirect!
    log_in
    assert_redirected_to bidding_bids_path(page: 2)

    delete accounts_session_path
    log_in
    assert_redirected_to root_path
  end

  # HEAD is routed like GET, so it asks for that page too.
  test "a HEAD request remembers the page like a GET" do
    head bidding_bids_path
    log_in
    assert_redirected_to bidding_bids_path
  end

  test "a failed password keeps the page to return to" do
    get bidding_bids_path
    post accounts_session_path, params: { email: user(23).email, password: "#{TEST_PASSWORD}x" }
    log_in
    assert_redirected_to bidding_bids_path
  end

  test "a guest who pressed register returns to the auction" do
    a = auction
    post bidding_auction_registration_path(a), headers: { "HTTP_REFERER" => bidding_auction_url(a) }
    log_in
    assert_redirected_to bidding_auction_url(a)
  end

  test "the login links on an auction and a lot lead back to them" do
    a = auction
    get bidding_auction_path(a)
    assert_select "a[href=?]", new_accounts_session_path(return_to: bidding_auction_path(a))
    lot = a.lots.first
    get bidding_lot_path(lot)
    link = new_accounts_session_path(return_to: bidding_lot_path(lot))
    assert_select "a[href=?]", link
    get link
    log_in
    assert_redirected_to bidding_lot_path(lot)
  end

  test "return_to never leaves the site" do
    [ "https://evil.test/x", "//evil.test/x", "javascript:alert(1)", "/\\evil.test/x", "evil.test", [ "/x" ] ].each do |bad|
      get new_accounts_session_path(return_to: bad)
      assert_response :success
      log_in
      assert_redirected_to root_path, "return_to=#{bad.inspect}"
      sign_out
    end
  end

  # The page to return to is kept in the session cookie, which holds about 4 KB.
  test "a very long address is dropped, not an error page" do
    get bidding_bids_path(q: "a" * 5000)
    assert_redirected_to new_accounts_session_path
    get new_accounts_session_path(return_to: "/#{"b" * 5000}")
    assert_response :success
    log_in
    assert_redirected_to root_path
  end

  test "a referer on another site is not followed" do
    post bidding_auction_registration_path(auction), headers: { "HTTP_REFERER" => "https://evil.test/x" }
    log_in
    assert_redirected_to root_path
  end
end
