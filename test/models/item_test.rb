# The rules of an item (docs/decision/product-onboarding.md, foundation design PR 4): what it must
# hold, who may own it and which status moves are allowed.
require "test_helper"

class ItemTest < ActiveSupport::TestCase
  # Written out here, so a change to Item::TRANSITIONS has to be meant.
  MOVES = {
    "pending_review" => %w[approved rejected info_requested withdrawn],
    "info_requested" => %w[pending_review withdrawn],
    "approved" => %w[withdrawn in_auction],
    "in_auction" => %w[sold approved],
    "rejected" => [],
    "sold" => [],
    "withdrawn" => []
  }.freeze

  def attributes(**over)
    { seller: user(11), title: "นาฬิกาตั้งโต๊ะ", description: "สภาพดี", category: "นาฬิกา", min_price_cents: 100_000 }.merge(over)
  end

  def build_item(**over) = Item.new(attributes(**over))

  # An item already in `status`, as the console or the bidding rules would have left it.
  def create_item(status: "pending_review")
    Item.create!(attributes).tap { |created| created.update_columns(status:) unless status == "pending_review" }
  end

  test "title, description and category are required, with their limits" do
    %i[title description category].each { |field| assert_not build_item(field => " ").valid?, field.to_s }
    assert build_item(title: "ก" * 200, description: "ก" * 5000, contact_channel: "ก" * 200).valid?
    assert_not build_item(title: "ก" * 201).valid?
    assert_not build_item(description: "ก" * 5001).valid?
    assert_not build_item(contact_channel: "ก" * 201).valid?
    assert build_item(contact_channel: nil).valid?
    assert_not build_item(category: "บ้าน").valid?
    Item::CATEGORIES.each { |category| assert build_item(category:).valid?, category }
  end

  test "the minimum price is a whole number of satang above 0" do
    [ nil, 0, -1, "1.5", "abc", "", 2**63 ].each { |value| assert_not build_item(min_price_cents: value).valid?, value.inspect }
    [ 1, "8500000", 2**63 - 1 ].each { |value| assert build_item(min_price_cents: value).valid?, value.inspect }
  end

  test "only an account with the selling right can own a new item" do
    [ user(21), user(1), nil ].each { |seller| assert_not build_item(seller:).valid?, seller&.id.inspect }
    assert build_item.valid?
  end

  test "a new item is pending_review" do
    assert Item.create!(attributes).pending_review?
  end

  test "editable only while pending_review or info_requested" do
    MOVES.each_key do |status|
      assert_equal %w[pending_review info_requested].include?(status), build_item(status:).editable?, status
    end
  end

  test "transition! follows the allowed moves and refuses the rest" do
    MOVES.each do |from, allowed|
      MOVES.each_key do |to|
        moved = create_item(status: from)
        if allowed.include?(to)
          moved.transition!(to)
          assert_equal to, moved.reload.status, "#{from} -> #{to}"
        else
          assert_raises(Item::InvalidTransition, "#{from} -> #{to}") { moved.transition!(to) }
          assert_equal from, moved.reload.status
        end
      end
    end
  end

  test "rejected, sold and withdrawn are final" do
    %w[rejected sold withdrawn].each do |status|
      assert_empty MOVES.keys.select { |to| build_item(status:).can_transition_to?(to) }, status
    end
  end

  test "transition! judges the row as it is now, not the object in hand" do
    stale = create_item(status: "approved")
    Item.where(id: stale.id).update_all(status: "in_auction")
    assert_raises(Item::InvalidTransition) { stale.transition!(:withdrawn) }
  end

  test "revise! changes the details together, or nothing when one is invalid" do
    revised = create_item
    revised.revise!(title: "ชื่อใหม่", min_price_cents: "200000")
    assert_equal [ "ชื่อใหม่", 200_000 ], revised.reload.values_at(:title, :min_price_cents)

    assert_raises(ActiveRecord::RecordInvalid) { revised.revise!(title: "อีกชื่อ", min_price_cents: "1.5") }
    assert_equal [ "ชื่อใหม่", 200_000 ], revised.reload.values_at(:title, :min_price_cents)
  end

  test "revise! refuses an item that is no longer editable" do
    approved = create_item(status: "approved")
    assert_raises(Item::NotEditable) { approved.revise!(title: "แก้ไม่ได้") }
    assert_equal "นาฬิกาตั้งโต๊ะ", approved.reload.title
  end

  test "revise! ignores seller_id and status" do
    revised = create_item
    revised.revise!(title: "ชื่อใหม่", seller_id: 12, status: "approved")
    assert_equal [ 11, "pending_review" ], revised.reload.values_at(:seller_id, :status)
  end

  test "removing the seller's right doesn't block status moves" do
    waiting = create_item
    user(11).update!(selling_right_at: nil)
    waiting.transition!(:approved)
    assert waiting.reload.approved?
  end
end
