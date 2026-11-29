# An admin's review of the items sellers send (docs/decision/product-onboarding.md,
# docs/specs/2026-11-29-rights-and-item-review-design.md).
#
# Connects: writes ItemReview and AuditLog rows and moves the Item. Called by the admin review
#   pages; the admin menu reads waiting_count. Messages are in config/locales/selling.th.yml.
# Rules: only an admin decides, only on an item waiting for review, and only on the item as the
#   admin saw it (lock_version). Reject and "ask for more" need a note. Any admin may review any
#   item.
module Selling
  module ItemReviews
    # A rule a person can run into; the message is Thai and safe to show.
    class Error < StandardError; end

    module_function

    # Longest waiting first: an item sent back for review waits from when it came back.
    def waiting = Item.where(status: "pending_review").order(:updated_at, :id)

    def waiting_count = waiting.count

    def decide!(item_id, admin:, decision:, lock_version:, note: nil)
      refuse(:admin_only) unless admin&.admin?
      refuse(:unknown_decision) unless ItemReview::DECISIONS.include?(decision)

      note = decision == "approved" ? nil : ItemReview.normalize_value_for(:note, note.to_s)
      refuse(:note_required) if decision != "approved" && note.nil?
      refuse(:note_too_long, count: ItemReview::NOTE_MAX) if note && note.length > ItemReview::NOTE_MAX

      Item.transaction(requires_new: true) do
        # Locked until the commit, so the seller's edit or withdrawal waits or has happened.
        item = Item.lock.find_by(id: item_id)
        refuse(:missing) unless item
        refuse(:not_waiting) unless item.pending_review?
        # The item changed after the admin opened it, so this decision is about something else.
        refuse(:changed) unless lock_version.to_s == item.lock_version.to_s

        item.transition!(decision)
        review = item.reviews.create!(admin:, decision:, note:)
        AuditLog.record!(action: "item.#{decision}", entity: item, actor: admin, data: { item_review_id: review.id })
        review
      end
    end

    def refuse(key, **values)
      raise Error, I18n.t("selling.reviews.errors.#{key}", locale: :th, **values)
    end

    private_class_method :refuse
  end
end
