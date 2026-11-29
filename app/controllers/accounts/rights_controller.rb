module Accounts
  # The logged-in account's identity, rights and requests
  # (docs/specs/2026-11-29-rights-and-item-review-design.md).
  class RightsController < MemberBaseController
    def show
      @user = current_user
      # The newest request of each kind says what the page shows while the right isn't held.
      @latest = @user.right_requests.oldest_first.index_by(&:kind)
    end
  end
end
