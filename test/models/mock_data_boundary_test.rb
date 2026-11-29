# Where mock data may exist (docs/plans/2026-11-29-accounts-login.md). Real accounts get ids from
# 1, the ids the mock records use, so production must hold no mock record about a user.
require "test_helper"

class MockDataBoundaryTest < ActiveSupport::TestCase
  setup { OnboardingStore.reset! }
  teardown { OnboardingStore.reset! }

  def with_production_env
    original = Rails.env
    Rails.env = "production"
    OnboardingStore.reset!
    yield
  ensure
    Rails.env = original
  end

  test "production has no mock records about users" do
    with_production_env do
      assert_not OnboardingStore.available?
      assert_empty OnboardingStore.all
      # No mock record can make someone eligible: only the right on their own row does.
      real = User.find(21)
      real.update!(bidding_right_at: nil)
      assert_not BuyerStanding.may_bid?(real)
    end
  end
end
