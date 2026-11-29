# The admin queue of right requests and the menu every admin page shares
# (docs/specs/2026-11-29-rights-and-item-review-design.md).
require "test_helper"

class Admin::Accounts::RightRequestsTest < ActionDispatch::IntegrationTest
  def asker(email, name, phone = "0812345678")
    User.create!(email:, display_name: name, password: TEST_PASSWORD)
      .tap { |account| account.verify_identity(full_name: "#{name} นามสกุล", phone:) }
  end

  def asked(account, kind = "bidding", note: nil) = ::Accounts::RightRequests.submit!(user: account, kind:, note:)

  def cards = css_select("[id^=right-request-]").map { |card| card["id"] }

  test "lives at /admin/accounts/right_requests" do
    assert_equal "/admin/accounts/right_requests", admin_accounts_right_requests_path
  end

  test "everyone but an admin gets 404" do
    request = asked(asker("a@example.test", "ก"))
    [ nil, 21 ].each do |id|
      sign_out
      login(id) if id
      get admin_accounts_right_requests_path
      assert_response :not_found
      post approve_admin_accounts_right_request_path(request)
      assert_response :not_found
      post reject_admin_accounts_right_request_path(request), params: { reason: "ก" }
      assert_response :not_found
    end
    assert request.reload.pending?
    assert_not request.user.bidding_right?
  end

  test "lists waiting requests oldest first with name, email, phone and note" do
    newer = asked(asker("b@example.test", "ข", "0912345678"), "selling")
    older = asked(asker("a@example.test", "ก"), note: "มีเงินฝาก <b>หนา</b>")
    older.update_columns(created_at: 2.days.ago)
    done = asked(asker("c@example.test", "ค"))
    ::Accounts::RightRequests.approve!(done.id, admin: user(1))

    login 1
    get admin_accounts_right_requests_path
    assert_response :success
    assert_equal [ "right-request-#{older.id}", "right-request-#{newer.id}" ], cards
    card = css_select("#right-request-#{older.id}").text
    [ "สิทธิ์ประมูล", "ก นามสกุล", "a@example.test", "0812345678", "มีเงินฝาก <b>หนา</b>" ].each do |text|
      assert_includes card, text
    end
    assert_select "#right-request-#{older.id} b", count: 0
    assert_includes css_select("#right-request-#{newer.id}").text, "สิทธิ์ขาย"
    assert_no_match(/translation missing/i, response.body)
  end

  test "approving grants the right and the request leaves the list" do
    request = asked(asker("a@example.test", "ก"))
    login 1
    post approve_admin_accounts_right_request_path(request)
    assert_redirected_to admin_accounts_right_requests_path
    follow_redirect!
    assert_select ".flash.notice", /อนุมัติแล้ว/
    assert_empty cards
    assert request.user.reload.bidding_right?
    assert_equal 1, request.reload.decided_by_id
  end

  test "rejecting needs a reason, which the user then reads" do
    account = asker("a@example.test", "ก")
    request = asked(account)
    login 1
    [ {}, { reason: "  " }, { reason: [ "ก" ] } ].each do |params|
      post reject_admin_accounts_right_request_path(request), params: params
      follow_redirect!
      assert_select ".flash.alert", /เหตุผล/
      assert request.reload.pending?
    end

    post reject_admin_accounts_right_request_path(request), params: { reason: "หลักฐานไม่พอ" }
    follow_redirect!
    assert_select ".flash.notice", /ไม่อนุมัติ/
    assert_empty cards

    sign_in_as account
    get accounts_rights_path
    assert_select "#right-bidding", /หลักฐานไม่พอ/
  end

  test "deciding a decided or missing request shows a message" do
    request = asked(asker("a@example.test", "ก"))
    ::Accounts::RightRequests.approve!(request.id, admin: user(2))
    login 1
    post reject_admin_accounts_right_request_path(request), params: { reason: "ก" }
    follow_redirect!
    assert_select ".flash.alert", /ตัดสินไปแล้ว/
    assert request.reload.approved?

    post approve_admin_accounts_right_request_path(0)
    follow_redirect!
    assert_select ".flash.alert", /ไม่พบ/
  end

  test "shows 50 at a time and how many wait in all" do
    accounts = (1..51).map { |n| User.create!(email: "n#{n}@example.test", display_name: "คน #{n}", password: TEST_PASSWORD) }
    accounts.each { |a| RightRequest.create!(user: a, kind: "bidding") }
    login 1
    get admin_accounts_right_requests_path
    assert_equal 50, cards.size
    assert_select "body", /รออยู่ 51 คำขอ/
  end

  test "the admin menu links auctions and right requests, with the number waiting" do
    asked(asker("a@example.test", "ก"))
    login 1
    { admin_accounts_right_requests_path => "คำขอสิทธิ์ (1)", admin_bidding_auctions_path => "จัดการ Auction" }.each do |page, current|
      get page
      assert_response :success
      assert_select "header nav a[href=?]", admin_bidding_auctions_path, "จัดการ Auction"
      assert_select "header nav a[href=?]", admin_accounts_right_requests_path, "คำขอสิทธิ์ (1)"
      assert_select "header nav a[aria-current=page]", current
      assert_select "header .accounts-nav"
    end
  end

  test "the auction pages keep their look" do
    login 1
    get admin_bidding_auctions_path
    assert_select "body.bidding main.bidding-page"
  end
end
