# A user's rights page and asking from it (docs/specs/2026-11-29-rights-and-item-review-design.md):
# what each right shows, what a request stores and what a request can't change.
require "test_helper"

class Accounts::RightRequestPagesTest < ActionDispatch::IntegrationTest
  def newcomer
    @newcomer ||= User.create!(email: "new@example.test", display_name: "ผู้ใช้ใหม่", password: TEST_PASSWORD)
  end

  def verified
    newcomer.tap { |account| account.verify_identity(full_name: "ผู้ขอ", phone: "0812345678") unless account.identity_verified? }
  end

  def ask(kind = "bidding", **params) = post(accounts_right_requests_path, params: { kind:, **params })

  # The part of the page about one right.
  def section(kind) = css_select("#right-#{kind}").text

  def ask_buttons = css_select("form[action='#{accounts_right_requests_path}'] input[name=kind]").map { |i| i["value"] }

  test "a guest is sent to log in" do
    assert_no_difference("RightRequest.count") { ask }
    assert_redirected_to new_accounts_session_path
  end

  test "an unverified user is pointed to the identity page and gets no request button" do
    sign_in_as newcomer
    get accounts_rights_path
    assert_select "a[href=?]", accounts_identity_path
    assert_empty ask_buttons
    assert_no_difference("RightRequest.count") { ask }
    follow_redirect!
    assert_select ".flash.alert", /ยืนยันตัวตน/
  end

  test "a verified user with no rights may ask for either" do
    sign_in_as verified
    get accounts_rights_path
    assert_equal %w[bidding selling], ask_buttons
    assert_select "#right-bidding textarea[name=note]"
    assert_select "#right-bidding label", /ข้อมูลประกอบ/
    assert_no_match(/translation missing/i, response.body)
  end

  test "each right shows as held, waiting, rejected with its reason, or open to ask" do
    sign_in_as verified
    ask "bidding", note: "มีเงินฝาก"
    assert_redirected_to accounts_rights_path
    follow_redirect!
    assert_select ".flash.notice", /ส่งคำขอแล้ว/
    assert_match "รอแอดมินตรวจ", section("bidding")
    assert_match "มีเงินฝาก", section("bidding")
    assert_equal %w[selling], ask_buttons

    Accounts::RightRequests.reject!(RightRequest.sole.id, admin: user(1), reason: "หลักฐานไม่พอ")
    get accounts_rights_path
    assert_match "ไม่อนุมัติ", section("bidding")
    assert_match "หลักฐานไม่พอ", section("bidding")
    assert_equal %w[bidding selling], ask_buttons, "after a rejection the right may be asked again"

    ask "bidding"
    Accounts::RightRequests.approve!(RightRequest.pending.sole.id, admin: user(1))
    get accounts_rights_path
    assert_match "มีสิทธิ์นี้แล้ว", section("bidding")
    assert_no_match(/หลักฐานไม่พอ/, section("bidding"))
    assert_equal %w[selling], ask_buttons
  end

  # Rights granted in the console before this page existed.
  test "a right held without identity still shows as held" do
    newcomer.update!(selling_right_at: Time.current)
    sign_in_as newcomer
    get accounts_rights_path
    assert_match "มีสิทธิ์นี้แล้ว", section("selling")
    assert_no_match(/มีสิทธิ์นี้แล้ว/, section("bidding"))
    assert_empty ask_buttons
    get new_selling_item_path
    assert_response :success
  end

  test "asking creates a waiting request for the logged-in user only" do
    sign_in_as verified
    assert_difference "RightRequest.count", 1 do
      ask "selling", note: "ขายนาฬิกา", user_id: 21, status: "approved", decided_by_id: 1,
        right_request: { status: "approved" }
    end
    made = RightRequest.sole
    assert_equal [ newcomer.id, "selling", "pending", nil ], made.values_at(:user_id, :kind, :status, :decided_by_id)
    assert_not newcomer.reload.selling_right?
  end

  test "asking twice leaves one request and says it is waiting" do
    sign_in_as verified
    ask
    assert_no_difference("RightRequest.count") { ask }
    follow_redirect!
    assert_select ".flash.alert", /รอตรวจ/
  end

  test "kind=admin, an array or a long note changes nothing and shows a message" do
    sign_in_as verified
    [ { kind: "admin" }, { kind: [ "bidding" ] }, { kind: { a: "1" } }, {}, { kind: "bidding", note: "ก" * 1001 } ].each do |bad|
      assert_no_difference "RightRequest.count" do
        post accounts_right_requests_path, params: bad
      end
      assert_redirected_to accounts_rights_path, bad.keys.inspect
      follow_redirect!
      assert_select ".flash.alert"
    end
    # A note that isn't text is left out; the request itself is fine.
    assert_difference("RightRequest.count", 1) { ask "bidding", note: { a: "1" } }
    assert_nil RightRequest.sole.note
    assert_not newcomer.reload.admin?
  end

  test "an admin sees a notice and cannot ask" do
    login 1
    get accounts_rights_path
    assert_empty ask_buttons
    assert_no_difference("RightRequest.count") { ask }
    assert_response :not_found
  end

  test "a user without the selling right is led to the rights page from selling" do
    sign_in_as newcomer
    get selling_root_path
    assert_select ".selling-notice", /ยังไม่มีสิทธิ์ขาย/
    assert_select ".selling-notice a[href=?]", accounts_rights_path
    assert_no_match(/ติดต่อแอดมิน/, response.body)
  end

  test "a user without the bidding right is led to the rights page from an auction" do
    auction = scheduled_auction
    sign_in_as newcomer
    get bidding_auction_path(auction)
    assert_select ".bidding-notice--warn", /ยังไม่มีสิทธิ์ประมูล/
    assert_select ".bidding-notice--warn a[href=?]", accounts_rights_path
  end

  test "an admin on an auction page reads that admin accounts don't bid" do
    auction = scheduled_auction
    login 1
    get bidding_auction_path(auction)
    assert_select ".bidding-notice--warn", /บัญชีแอดมินไม่เข้าร่วมประมูล/
    assert_select ".bidding-notice--warn a[href=?]", accounts_rights_path, count: 0
  end

  def scheduled_auction
    Auction.create!(title: "งานทดสอบ", auction_type: "sealed_first_price", starts_at: 1.day.from_now,
      ends_at: 2.days.from_now, created_by_id: 1).tap do |auction|
      auction.add_item!(approved_items.first)
      auction.schedule!
    end
  end
end
