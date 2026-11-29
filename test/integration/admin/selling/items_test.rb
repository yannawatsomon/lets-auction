# The admin's item review pages (docs/specs/2026-11-29-rights-and-item-review-design.md): who
# reaches them, what they show and what each decision does.
require "test_helper"

class Admin::Selling::ItemsTest < ActionDispatch::IntegrationTest
  PENDING = 201      # seller 11
  OTHER_PENDING = 108
  APPROVED = 203

  def rows = css_select("table.list tbody tr").map { |row| row["id"] }

  def decide(action, id: PENDING, **params)
    post public_send("#{action}_admin_selling_item_path", id),
      params: { lock_version: Item.find_by(id:)&.lock_version }.merge(params)
  end

  test "lives at /admin/selling/items" do
    assert_equal [ "/admin/selling/items", "/admin/selling/items/201" ], [ admin_selling_items_path, admin_selling_item_path(PENDING) ]
  end

  test "everyone but an admin gets 404" do
    [ nil, 11, 21 ].each do |id|
      sign_out
      login(id) if id
      [ -> { get admin_selling_items_path }, -> { get admin_selling_item_path(PENDING) },
        -> { decide(:approve) }, -> { decide(:reject, note: "ก") }, -> { decide(:request_info, note: "ก") } ].each do |request|
        assert_no_difference("ItemReview.count") { request.call }
        assert_response :not_found
      end
    end
    assert item(PENDING).pending_review?
  end

  test "lists items waiting for review, longest waiting first" do
    item(OTHER_PENDING).update_columns(updated_at: 1.day.ago)
    item(PENDING).update_columns(updated_at: 2.days.ago)
    login 1
    get admin_selling_items_path
    assert_response :success
    assert_equal [ "item-#{PENDING}", "item-#{OTHER_PENDING}" ], rows
    assert_select "#item-#{PENDING} a[href=?]", admin_selling_item_path(PENDING)
    assert_select "body", /รอตรวจ 2 ชิ้น/
    assert_no_match(/translation missing/i, response.body)
  end

  test "an empty queue says so" do
    Item.where(status: "pending_review").update_all(status: "approved")
    login 1
    get admin_selling_items_path
    assert_select "body", /ไม่มีสินค้ารอตรวจ/
  end

  test "the item page shows the details and the seller, never the contact channel" do
    item(PENDING).update!(contact_channel: "line:secret-id", description: "บรรทัดแรก\n<b>หนา</b>")
    user(11).update!(full_name: "ผู้ขาย นามสกุล")
    login 1
    get admin_selling_item_path(PENDING)
    assert_response :success
    [ item(PENDING).title, "นาฬิกา", "85,000", "ผู้ขาย S-08", "ผู้ขาย นามสกุล", "seller-a@example.test", "<b>หนา</b>" ].each do |text|
      assert_includes css_select("main").text, text
    end
    assert_select "main b", count: 0
    assert_not_includes response.body, "secret-id"
    assert_select "form[action=?] input[name=lock_version][value=?]",
      approve_admin_selling_item_path(PENDING), item(PENDING).lock_version.to_s
    assert_select "form[action=?] textarea[name=note][required]", reject_admin_selling_item_path(PENDING)
    assert_select "form[action=?] textarea[name=note][required]", request_info_admin_selling_item_path(PENDING)
    assert_select ".admin-warning", count: 0
  end

  test "approve, reject and ask for more work from the page" do
    login 1
    { approve: [ PENDING, "approved", "อนุมัติ" ], reject: [ OTHER_PENDING, "rejected", "ไม่อนุมัติ" ] }.each do |action, (id, status, said)|
      decide(action, id:, note: "เหตุผลทดสอบ")
      assert_redirected_to admin_selling_items_path
      follow_redirect!
      assert_select ".flash.notice", /#{said}/
      assert_equal status, item(id).status
      assert_not_includes rows, "item-#{id}"
    end

    item(APPROVED).update_columns(status: "pending_review")
    decide(:request_info, id: APPROVED, note: "ขอข้อมูลที่มา")
    follow_redirect!
    assert_select ".flash.notice", /ขอข้อมูลเพิ่ม/
    assert item(APPROVED).info_requested?
    assert_equal 1, ItemReview.where(item_id: APPROVED, admin_id: 1).count
  end

  test "a decision without a note, or on a stale page, shows a message and changes nothing" do
    login 1
    [ [ :reject, {} ], [ :request_info, { note: "  " } ], [ :reject, { note: [ "ก" ] } ],
      [ :approve, { lock_version: 99 } ], [ :approve, { lock_version: [ "0" ] } ] ].each do |action, params|
      assert_no_difference("ItemReview.count") { decide(action, **params) }
      assert_redirected_to admin_selling_item_path(PENDING), params.inspect
      follow_redirect!
      assert_select ".flash.alert"
    end
    assert item(PENDING).pending_review?
  end

  test "forged fields are ignored" do
    login 1
    decide(:approve, status: "sold", admin_id: 2, decision: "rejected", seller_id: 12)
    assert_equal [ "approved", 11 ], item(PENDING).values_at(:status, :seller_id)
    assert_equal [ 1, "approved" ], ItemReview.sole.values_at(:admin_id, :decision)
  end

  test "a decided item shows its history and no buttons" do
    login 1
    decide(:reject, note: "เหตุผลแรก")
    get admin_selling_item_path(PENDING)
    assert_response :success
    history = css_select(".admin-history").text
    [ "ไม่อนุมัติ", "เหตุผลแรก", "แอดมิน A" ].each { |text| assert_includes history, text }
    assert_select "form[action=?]", approve_admin_selling_item_path(PENDING), count: 0

    decide(:approve)
    follow_redirect!
    assert_select ".flash.alert", /ไม่ได้รอตรวจ/
  end

  test "a missing item answers 404, or a message when deciding" do
    login 1
    get admin_selling_item_path(0)
    assert_response :not_found
    post approve_admin_selling_item_path(0), params: { lock_version: 0 }
    assert_redirected_to admin_selling_items_path
    follow_redirect!
    assert_select ".flash.alert", /ไม่พบ/
  end

  test "a warning says when the seller no longer holds the right" do
    user(11).update!(selling_right_at: nil)
    login 1
    get admin_selling_item_path(PENDING)
    assert_select ".admin-warning", /ไม่มีสิทธิ์ขาย/
  end

  test "the admin menu counts the items waiting" do
    login 1
    { admin_selling_items_path => "ตรวจสินค้า (2)", admin_selling_item_path(PENDING) => "ตรวจสินค้า (2)",
      admin_bidding_auctions_path => "จัดการ Auction" }.each do |page, current|
      get page
      assert_select "header nav a[href=?]", admin_selling_items_path, "ตรวจสินค้า (2)"
      assert_select "header nav a[aria-current=page]", current
    end
  end
end
