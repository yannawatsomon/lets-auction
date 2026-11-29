# One decision an admin made on an item (docs/decision/product-onboarding.md).
#
# Connects: belongs to the Item and the deciding admin. Written only through Selling::ItemReviews,
#   which holds the rules; the seller reads the latest note under /selling.
# Rules: never changed or deleted. Every decision but an approval carries a note. The decision is
#   the status the item moved to; the column isn't "action", which a Rails request already uses.
class ItemReview < ApplicationRecord
  class AppendOnly < StandardError; end

  DECISIONS = %w[approved rejected info_requested].freeze
  NOTE_MAX = 1000

  belongs_to :item, inverse_of: :reviews
  belongs_to :admin, class_name: "User"

  # PostgreSQL refuses null bytes. A form sends a line break as two characters but counts it once
  # against maxlength, so it is stored and measured as one.
  normalizes :note, with: ->(text) { text.delete("\u0000").gsub("\r\n", "\n").strip.presence }

  validates :decision, inclusion: { in: DECISIONS }
  validates :note, length: { maximum: NOTE_MAX }
  validates :note, presence: true, unless: -> { decision == "approved" }

  before_update { raise AppendOnly, "item reviews can't be changed" }
  before_destroy { raise AppendOnly, "item reviews can't be deleted" }

  def readonly? = persisted? || super
end
