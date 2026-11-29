# Asking for the bidding or selling right, and deciding on it
# (docs/specs/2026-11-29-rights-and-item-review-design.md).
#
# Connects: writes RightRequest, the right's timestamp on User and AuditLog rows. Called by the
#   rights page, the admin queue and the sample data. Messages are in
#   config/locales/accounts.th.yml.
# Rules: a verified, non-admin account may ask for a right it doesn't hold, one waiting request per
#   kind. Only an admin decides, once. Approval grants the right; a rejection needs a reason.
module Accounts
  module RightRequests
    # A rule a person can run into; the message is Thai and safe to show.
    class Error < StandardError; end

    module_function

    # For the admin menu.
    def waiting_count = RightRequest.pending.count

    def submit!(user:, kind:, note: nil)
      refuse(:unknown_kind) unless RightRequest::KINDS.include?(kind)

      RightRequest.transaction(requires_new: true) do
        # Read again under a lock: the caller's copy may be old, and an approval in progress must
        # finish before the right is judged.
        account = User.lock.find(user.id)
        refuse(:admin_account) if account.admin?
        refuse(:unverified) unless account.identity_verified?
        refuse(:held) if account.holds_right?(kind)
        refuse(:waiting) if account.right_requests.pending.exists?(kind:)

        request = account.right_requests.new(kind:, note: note&.to_s)
        refuse(:note_too_long, count: RightRequest::NOTE_MAX) unless request.valid?
        request.tap(&:save!)
      end
    rescue ActiveRecord::RecordNotUnique
      refuse(:waiting)
    end

    # Grants the right and records the admin. The account is locked before anything is written, the
    # order submit! also takes, so the two can't deadlock.
    def approve!(id, admin:)
      decide(id, admin) do |request|
        account = User.lock.find(request.user_id)
        refuse(:admin_account) if account.admin?

        unless account.holds_right?(request.kind)
          account.update!("#{request.kind}_right_at": Time.current)
          AuditLog.record!(action: "user.#{request.kind}_right_granted", entity: account, actor: admin,
            data: { right_request_id: request.id })
        end
        finish(request, "approved", admin)
      end
    end

    def reject!(id, admin:, reason:)
      reason = reason.to_s.delete("\u0000").strip
      refuse(:reason_required) if reason.empty?
      refuse(:reason_too_long, count: RightRequest::REASON_MAX) if reason.length > RightRequest::REASON_MAX

      decide(id, admin) { |request| finish(request, "rejected", admin, reason:) }
    end

    # One decision per request: its row stays locked from the "still waiting?" check to the commit.
    def decide(id, admin)
      refuse(:admin_only) unless admin&.admin?

      RightRequest.transaction(requires_new: true) do
        request = RightRequest.lock.find_by(id:)
        refuse(:missing) unless request
        refuse(:decided) unless request.pending?

        yield request
        request
      end
    end

    # The audit row names ids only: the reason is free text about a person.
    def finish(request, status, admin, reason: nil)
      request.update!(status:, reason:, decided_by: admin, decided_at: Time.current)
      AuditLog.record!(action: "right_request.#{status}", entity: request, actor: admin,
        data: { user_id: request.user_id, kind: request.kind })
    end

    def refuse(key, **values)
      raise Error, I18n.t("accounts.right_requests.errors.#{key}", locale: :th, **values)
    end

    private_class_method :decide, :finish, :refuse
  end
end
