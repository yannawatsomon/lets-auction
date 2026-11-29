# Where mock data may exist (docs/plans/2026-11-29-accounts-login.md). Real accounts get ids from
# 1, the ids the mock records use, so production must hold no mock record about a user; pages must
# also cope with a mock record whose user doesn't exist.
require "test_helper"

module MockStores
  def reset_mock_stores
    OnboardingStore.reset!
    ProductOnboarding::Store.reset!
  end
end

class MockDataBoundaryTest < ActiveSupport::TestCase
  include MockStores

  setup { reset_mock_stores }
  teardown { reset_mock_stores }

  def with_production_env
    original = Rails.env
    Rails.env = "production"
    reset_mock_stores
    yield
  ensure
    Rails.env = original
  end

  test "production has no mock records about users" do
    with_production_env do
      assert_empty MockData.items
      assert_empty ProductOnboarding::Store.all
      assert_empty OnboardingStore.all
      # No mock record can make someone eligible: only the right on their own row does.
      real = User.find(21)
      real.update!(bidding_right_at: nil)
      assert_not BuyerStanding.may_bid?(real)
    end
  end

  test "mock records whose user is missing still load" do
    Session.delete_all
    User.delete_all
    ProductOnboarding::Store.reset!
    assert_equal 3, ProductOnboarding::Store.all.size
    assert_nil AuctionItems.seller(MockData.items.first)
    assert_nil MockData.items.first.seller
  end
end

class MockDataMissingUserPagesTest < ActionDispatch::IntegrationTest
  include MockStores

  setup { reset_mock_stores }

  def auction(schedule:)
    a = Auction.create!(title: "งาน", auction_type: "sealed_first_price", starts_at: 1.day.from_now,
      ends_at: 2.days.from_now, created_by_id: 1)
    busy = AuctionLot.where(status: AuctionLot::OPEN_STATUSES).pluck(:item_id)
    a.add_item!(MockData.approved_items.reject { |i| busy.include?(i.id) }.min_by(&:min_price_cents))
    a.schedule! if schedule
    a
  end

  test "admin pages cope with a missing user" do
    scheduled = auction(schedule: true)
    AuctionParticipant.register!(auction: scheduled, user: User.find(22))
    draft = auction(schedule: false)
    User.where(id: [ 11, 12, 22 ]).delete_all

    login(1)
    get admin_bidding_auction_path(scheduled)
    assert_response :success
    assert_select ".bidding-pick__title", text: "ผู้ใช้ #22"
    get admin_bidding_auction_path(draft)
    assert_response :success
    assert_select ".bidding-pick__sub"
  end
end
