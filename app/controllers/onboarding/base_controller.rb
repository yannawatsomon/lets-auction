# The old onboarding pages (docs/decision/user-onboarding.md): identity, income, score, result.
# They decide nothing: the bidding right says who may bid (product-direction.md).
#
# Connects: require_login (Accounts::Authentication); OnboardingStore; the controllers below it.
# Rules: any signed-in user who isn't an admin, in development and test only. The live site
#   answers 404, so nobody can type a real national ID into it.
# Mock: answers live in process memory until foundation step 2 puts them in tables.
module Onboarding
  class BaseController < ApplicationController
    layout "onboarding"
    before_action :require_mock_environment
    before_action :require_login
    before_action :refuse_admin

    private

    def require_mock_environment
      head :not_found unless OnboardingStore.available?
    end

    # An admin account has nothing to verify.
    def refuse_admin
      head :not_found if current_user.admin?
    end

    def find_onboarding = OnboardingStore.find(current_user.id)
  end
end
