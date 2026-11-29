# Where mock data may exist (docs/plans/2026-11-29-accounts-login.md). Real accounts get ids from
# 1, the ids the mock records use, so production must hold no mock record about a user.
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
end
