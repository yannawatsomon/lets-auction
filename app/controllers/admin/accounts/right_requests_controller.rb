module Admin
  module Accounts
    # The queue of right requests and the decision on each
    # (docs/specs/2026-11-29-rights-and-item-review-design.md).
    #
    # Connects: ::Accounts::RightRequests holds the rules and the messages; written ::Accounts
    #   because Accounts alone means this admin namespace here.
    class RightRequestsController < ::Admin::BaseController
      PER_PAGE = 50
      around_action :in_thai

      # Oldest first, so deciding the ones shown brings up the rest.
      def index
        @waiting = ::Accounts::RightRequests.waiting_count
        @requests = RightRequest.pending.oldest_first.includes(:user).limit(PER_PAGE)
      end

      def approve
        decide(t(".done")) { ::Accounts::RightRequests.approve!(params[:id], admin: current_user) }
      end

      def reject
        reason = params[:reason] if params[:reason].is_a?(String)
        decide(t(".done")) { ::Accounts::RightRequests.reject!(params[:id], admin: current_user, reason:) }
      end

      private

      def in_thai(&) = I18n.with_locale(:th, &)

      def decide(done)
        yield
        redirect_to admin_accounts_right_requests_path, notice: done, status: :see_other
      rescue ::Accounts::RightRequests::Error => e
        redirect_to admin_accounts_right_requests_path, alert: e.message, status: :see_other
      end
    end
  end
end
