# The sample items for development and test (db/sample_items.yml). Production must never get them.
require "test_helper"

class Selling::SampleItemsTest < ActiveSupport::TestCase
  IDS = [ *101..108, 201, 202, 203 ].freeze

  setup { Item.delete_all } # the fixtures load the same items

  def seed! = Selling::SampleItems.seed!

  def mine(id)
    Item.create!(id:, seller: user(11), title: "ของฉัน", description: "ของฉัน", category: "นาฬิกา", min_price_cents: 100)
  end

  test "creates the sample ids with their sellers and statuses, and is safe to repeat" do
    2.times { seed! }
    assert_equal IDS, Item.order(:id).pluck(:id)
    assert_equal [ 11, 12 ], Item.distinct.order(:seller_id).pluck(:seller_id)
    assert_equal [ *101..107, 203 ], Item.approved.order(:id).pluck(:id)
    assert_equal %w[pending_review pending_review info_requested], Item.find(108, 201, 202).map(&:status)
    assert_operator mine(nil).id, :>, 203
  end

  test "does nothing in production" do
    original = Rails.env
    Rails.env = "production"
    seed!
    assert_equal 0, Item.count
  ensure
    Rails.env = original
  end

  test "leaves an id used by a different item alone" do
    taken = mine(101)
    capture_io { seed! }
    assert_equal "ของฉัน", taken.reload.title
    assert_equal IDS, Item.order(:id).pluck(:id)
  end
end
