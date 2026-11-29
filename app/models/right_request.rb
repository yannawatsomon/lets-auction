# One account asking for the bidding or selling right
# (docs/specs/2026-11-29-rights-and-item-review-design.md).
#
# Connects: belongs to the asking User and to the admin who decided. Written only through
#   Accounts::RightRequests, which holds the rules; read by the rights page and the admin queue.
# Rules: one pending request per account and kind (unique index). A decision records who and when;
#   a rejection also why.
class RightRequest < ApplicationRecord
  KINDS = %w[bidding selling].freeze
  STATUSES = %w[pending approved rejected].freeze
  NOTE_MAX = 1000
  REASON_MAX = 500

  belongs_to :user
  belongs_to :decided_by, class_name: "User", optional: true

  # PostgreSQL refuses null bytes in text. A form sends a line break as two characters but counts
  # it once against maxlength, so it is stored and measured as one.
  normalizes :note, :reason, with: ->(text) { text.delete("\u0000").gsub("\r\n", "\n").strip.presence }

  validates :kind, inclusion: { in: KINDS }
  validates :status, inclusion: { in: STATUSES }
  validates :note, length: { maximum: NOTE_MAX }
  validates :reason, length: { maximum: REASON_MAX }

  scope :pending, -> { where(status: "pending") }
  scope :oldest_first, -> { order(:created_at, :id) }

  def pending? = status == "pending"

  def approved? = status == "approved"

  def rejected? = status == "rejected"
end
