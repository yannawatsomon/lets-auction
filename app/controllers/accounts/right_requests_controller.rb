module Accounts
  # Asking for the bidding or selling right from the rights page
  # (docs/specs/2026-11-29-rights-and-item-review-design.md).
  #
  # Connects: Accounts::RightRequests holds the rules and the messages.
  # Rules: only `kind` and `note` come from the form, and only as text; the account asking is
  #   always the logged-in one.
  class RightRequestsController < MemberBaseController
    before_action :refuse_admin_writes

    def create
      kind, note = params.values_at(:kind, :note).map { |value| value if value.is_a?(String) }
      RightRequests.submit!(user: current_user, kind:, note:)
      redirect_to accounts_rights_path, notice: t(".done"), status: :see_other
    rescue RightRequests::Error => e
      redirect_to accounts_rights_path, alert: e.message, status: :see_other
    end
  end
end
