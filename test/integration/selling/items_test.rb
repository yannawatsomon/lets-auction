# The seller pages under /selling (foundation design PR 4; rules from
# docs/decision/product-onboarding.md): who may list items, what they see and what they may change.
require "test_helper"

class Selling::ItemsTest < ActionDispatch::IntegrationTest
  # Sample accounts and items (db/sample_users.yml, db/sample_items.yml).
  SELLER = 11
  OTHER_SELLER = 12
  BIDDER = 21
  ADMIN = 1
  PENDING = 201
  INFO_REQUESTED = 202
  APPROVED = 203 # the other seller's

  def form(**over)
    { item: { title: "ของใหม่", description: "สภาพดี", category: "นาฬิกา", price: "85,000.50", contact_channel: "" }.merge(over) }
  end

  def snapshot = Item.order(:id).map { |i| i.attributes.except("updated_at") }

  test "guests are sent to login" do
    [ -> { get selling_root_path }, -> { get new_selling_item_path }, -> { post selling_items_path, params: form },
      -> { delete selling_item_path(PENDING) } ].each do |request|
      assert_no_difference("Item.count") { request.call }
      assert_redirected_to new_accounts_session_path
    end
    assert item(PENDING).pending_review?
  end

  test "a user without the selling right, and an admin, see the notice and get 404 on every write" do
    [ BIDDER, ADMIN ].each do |id|
      login(id)
      get selling_root_path
      assert_response :success
      assert_select ".selling-notice", /ยังไม่มีสิทธิ์ขาย/
      assert_select "a[href=?]", new_selling_item_path, count: 0

      get new_selling_item_path
      assert_response :not_found
      assert_no_difference("Item.count") { post selling_items_path, params: form }
      assert_response :not_found
    end
  end

  test "a seller whose right was removed still sees their items and can change nothing" do
    user(SELLER).update!(selling_right_at: nil)
    login(SELLER)
    before = snapshot

    get selling_root_path
    assert_select "table.list tbody tr", count: user(SELLER).items.count
    assert_select ".selling-notice", /ยังไม่มีสิทธิ์ขาย/
    assert_select "a[href=?]", edit_selling_item_path(PENDING), count: 0

    [ -> { get edit_selling_item_path(PENDING) }, -> { patch selling_item_path(PENDING), params: form },
      -> { delete selling_item_path(PENDING) }, -> { post resubmit_selling_item_path(INFO_REQUESTED) } ].each do |request|
      request.call
      assert_response :not_found
    end
    assert_equal before, snapshot
  end

  test "a seller creates an item: pending review, theirs, exact satang" do
    login(SELLER)
    get new_selling_item_path
    assert_response :success
    Item::CATEGORIES.each { |category| assert_select "select[name='item[category]'] option", text: category }

    assert_difference("Item.count", 1) { post selling_items_path, params: form }
    created = Item.order(:id).last
    assert_equal [ SELLER, "pending_review", 8_500_050, nil ],
      created.values_at(:seller_id, :status, :min_price_cents, :contact_channel)
    assert_redirected_to selling_root_path
    follow_redirect!
    assert_select "table.list td", text: /ของใหม่/
  end

  test "a forged seller_id or status is ignored" do
    login(SELLER)
    post selling_items_path, params: form(seller_id: OTHER_SELLER, status: "approved")
    assert_equal [ SELLER, "pending_review" ], Item.order(:id).last.values_at(:seller_id, :status)

    patch selling_item_path(PENDING), params: form(seller_id: OTHER_SELLER, status: "approved")
    assert_equal [ SELLER, "pending_review" ], item(PENDING).values_at(:seller_id, :status)
  end

  test "a bad price is refused in Thai and keeps what was typed" do
    login(SELLER)
    [ "", "abc", "-5", "+5", "1.234", "0", "1e5", "99999999999999999999" ].each do |price|
      assert_no_difference("Item.count", price.inspect) { post selling_items_path, params: form(price:) }
      assert_response :unprocessable_content
      assert_select ".flash.alert", /ราคาขั้นต่ำ/
      assert_select "input[name='item[price]'][value=?]", price
    end
  end

  test "missing fields are refused in Thai and keep what was typed" do
    login(SELLER)
    assert_no_difference("Item.count") do
      post selling_items_path, params: form(title: " ", category: "", description: "", contact_channel: "โทร")
    end
    assert_response :unprocessable_content
    [ /ชื่อสินค้า/, /หมวด/, /รายละเอียด/ ].each { |message| assert_select ".flash.alert li", message }
    assert_select "input[name='item[contact_channel]'][value=?]", "โทร"
    assert_no_match(/translation missing/i, response.body)
  end

  test "a seller sees only their own items, with the actions each status allows" do
    login(SELLER)
    get selling_root_path

    assert_select "table.list tbody tr", count: user(SELLER).items.count
    assert_select "table.list td", text: /Vintage dress watch/
    assert_select "table.list td", text: /Oil painting/, count: 0
    assert_select "a[href=?]", edit_selling_item_path(PENDING)
    assert_select "a[href=?]", edit_selling_item_path(101), count: 0 # approved
    assert_select "form[action=?]", resubmit_selling_item_path(INFO_REQUESTED)
    assert_select "form[action=?]", resubmit_selling_item_path(PENDING), count: 0
    assert_select "form[action=?] input[name=_method][value=delete]", selling_item_path(101)
  end

  test "the status filter ignores an unknown status" do
    login(SELLER)
    get selling_root_path(status: "info_requested")
    assert_select "table.list tbody tr", count: 1

    get selling_root_path(status: "nonsense")
    assert_select "table.list tbody tr", count: user(SELLER).items.count
  end

  test "the list is newest first, 20 a page" do
    user(SELLER).items.destroy_all
    made = Array.new(22) do |n|
      user(SELLER).items.create!(title: "ชิ้นที่ #{n}", description: "ก", category: "นาฬิกา", min_price_cents: 100,
        created_at: n.minutes.ago)
    end
    login(SELLER)

    get selling_root_path
    assert_select "table.list tbody tr", count: 20
    assert_select "table.list tbody tr:first-child", /#{made.first.title}/
    assert_select "a[href=?]", selling_root_path(page: 2)

    get selling_root_path(page: 2)
    assert_select "table.list tbody tr", count: 2
    assert_select "table.list td", text: /ชิ้นที่ 21/
  end

  test "another seller's item is 404 and unchanged" do
    login(OTHER_SELLER)
    before = snapshot
    [ -> { get edit_selling_item_path(PENDING) }, -> { patch selling_item_path(PENDING), params: form },
      -> { delete selling_item_path(PENDING) }, -> { post resubmit_selling_item_path(INFO_REQUESTED) } ].each do |request|
      request.call
      assert_response :not_found
    end
    assert_equal before, snapshot
  end

  test "editing changes an item that is still editable" do
    login(SELLER)
    get edit_selling_item_path(PENDING)
    assert_select "input[name='item[title]'][value=?]", item(PENDING).title
    assert_select "input[name='item[price]'][value=?]", "85,000.00"

    patch selling_item_path(PENDING), params: form(title: "แก้แล้ว", price: "90,000")
    assert_redirected_to selling_root_path
    assert_equal [ "แก้แล้ว", 9_000_000, "pending_review" ], item(PENDING).values_at(:title, :min_price_cents, :status)

    patch selling_item_path(PENDING), params: form(title: "ยังไม่บันทึก", price: "abc")
    assert_response :unprocessable_content
    assert_select "input[name='item[title]'][value=?]", "ยังไม่บันทึก"
    assert_equal "แก้แล้ว", item(PENDING).title
  end

  test "an approved item can't be edited" do
    login(OTHER_SELLER)
    before = snapshot
    get edit_selling_item_path(APPROVED)
    assert_redirected_to selling_root_path
    patch selling_item_path(APPROVED), params: form
    assert_redirected_to selling_root_path
    assert flash[:alert].present?
    assert_equal before, snapshot
  end

  test "resubmit only after a request for information" do
    login(SELLER)
    post resubmit_selling_item_path(INFO_REQUESTED)
    assert item(INFO_REQUESTED).pending_review?

    post resubmit_selling_item_path(PENDING)
    assert_redirected_to selling_root_path
    assert_equal "ทำรายการนี้ไม่ได้ในสถานะปัจจุบันของสินค้า", flash[:alert]
    assert item(PENDING).pending_review?
  end

  test "withdraw works until the item is in an auction" do
    login(SELLER)
    delete selling_item_path(PENDING)
    assert item(PENDING).withdrawn?

    item(INFO_REQUESTED).update_columns(status: "in_auction")
    delete selling_item_path(INFO_REQUESTED)
    assert item(INFO_REQUESTED).in_auction?
    assert flash[:alert].present?
  end

  def review(decision, note: nil, id: PENDING)
    ::Selling::ItemReviews.decide!(id, admin: user(ADMIN), decision:, note:, lock_version: item(id).lock_version)
  end

  test "the seller reads the latest note on the list and the edit page" do
    review("info_requested", note: "ขอที่มาของนาฬิกา")
    login(SELLER)
    get selling_root_path
    assert_select "table.list td .selling-note", /ขอที่มาของนาฬิกา/
    assert_select ".selling-note", count: 1
    get edit_selling_item_path(PENDING)
    assert_select ".selling-note", /ขอที่มาของนาฬิกา/

    # Still shown while the item waits again, until a later decision replaces it.
    post resubmit_selling_item_path(PENDING)
    get selling_root_path
    assert_select ".selling-note", /ขอที่มาของนาฬิกา/
    review("rejected", note: "ไม่รับสินค้านี้")
    get selling_root_path
    assert_select ".selling-note", /ไม่รับสินค้านี้/
    assert_select ".selling-note", text: /ขอที่มาของนาฬิกา/, count: 0

    login(OTHER_SELLER)
    get selling_root_path
    assert_select ".selling-note", count: 0
  end

  test "an approved item shows no old note" do
    review("info_requested", note: "ขอที่มา")
    item(PENDING).transition!(:pending_review)
    review("approved")
    login(SELLER)
    get selling_root_path
    assert_select ".selling-note", count: 0
  end

  test "the header links sellers to their items, and nobody else" do
    get root_path
    assert_select ".accounts-nav a[href=?]", selling_root_path, count: 0
    login(BIDDER)
    get root_path
    assert_select ".accounts-nav a[href=?]", selling_root_path, count: 0
    login(SELLER)
    get root_path
    assert_select ".accounts-nav a[href=?]", selling_root_path
  end

  test "the old product onboarding address is gone" do
    login(SELLER)
    get "/product-onboarding"
    assert_response :not_found
  end

  test "the contact channel never reaches the logs" do
    filter = ActiveSupport::ParameterFilter.new(Rails.application.config.filter_parameters)
    assert_equal "[FILTERED]", filter.filter("item" => { "contact_channel" => "081" }).dig("item", "contact_channel")
  end
end
