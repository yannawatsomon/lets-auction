module Accounts
  # The logged-in account's identity and rights (docs/specs/2026-11-29-rights-and-item-review-design.md).
  class RightsController < MemberBaseController
    def show
      @user = current_user
    end
  end
end
