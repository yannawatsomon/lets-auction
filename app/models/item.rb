# An item a seller lists, which an admin must approve before it can go into an auction
# (docs/decision/product-onboarding.md).
#
# Connects: belongs to its seller (User) and has the admin's ItemReview rows. Bidding reads items
#   only through AuctionItems; sellers work on them under /selling and admins decide through
#   Selling::ItemReviews. Sample items: Selling::SampleItems.
# Rules: the status moves only along TRANSITIONS, through transition!. The details change only
#   while pending_review or info_requested, through revise!. Both lock the row first, so each is
#   judged on the item as it is now. The minimum price is the seller's, in satang. A new item
#   needs a seller who holds the selling right; losing the right later doesn't freeze its status.
#   lock_version goes up with every change, which is how a review notices one.
class Item < ApplicationRecord
  class InvalidTransition < StandardError; end
  class NotEditable < StandardError; end

  TRANSITIONS = {
    "pending_review" => %w[approved rejected info_requested withdrawn],
    "info_requested" => %w[pending_review withdrawn],
    "approved" => %w[withdrawn in_auction],
    "in_auction" => %w[sold approved],
    "rejected" => [],
    "sold" => [],
    "withdrawn" => []
  }.freeze
  STATUSES = TRANSITIONS.keys.freeze

  CATEGORIES = [ "อัญมณี", "นาฬิกา", "ศิลปะ", "ของสะสม", "ยานยนต์", "เฟอร์นิเจอร์", "อิเล็กทรอนิกส์", "กล้อง", "อื่น ๆ" ].freeze

  # What revise! may change. Never the seller or the status.
  REVISABLE = %i[title category description contact_channel min_price_cents].freeze

  MAX_PRICE_CENTS = (2**63) - 1

  belongs_to :seller, class_name: "User", inverse_of: :items
  # Oldest first. No dependent option: the database refuses to delete a reviewed item.
  has_many :reviews, -> { order(:created_at, :id) }, class_name: "ItemReview", inverse_of: :item

  normalizes :title, :description, with: ->(text) { text.strip }
  normalizes :contact_channel, with: ->(text) { text.strip.presence }

  validates :title, presence: true, length: { maximum: 200 }
  validates :description, presence: true, length: { maximum: 5000 }
  validates :category, presence: true, inclusion: { in: CATEGORIES, allow_blank: true }
  validates :contact_channel, length: { maximum: 200 }
  validates :status, inclusion: { in: STATUSES }
  # Judged on what was typed: "1.5" is refused, not rounded to 1.
  validates :min_price_cents, numericality: { only_integer: true, greater_than: 0, less_than_or_equal_to: MAX_PRICE_CENTS }
  validate :seller_may_sell, on: :create

  # No Rails enum: its bang methods would change the status without asking TRANSITIONS.
  STATUSES.each { |name| define_method(:"#{name}?") { status == name } }

  scope :approved, -> { where(status: "approved") }

  def editable? = pending_review? || info_requested?

  def latest_review = reviews.last

  def can_transition_to?(to) = TRANSITIONS.fetch(status, []).include?(to.to_s)

  def transition!(to)
    to = to.to_s
    with_lock do
      raise InvalidTransition, "cannot move an item from #{status} to #{to}" unless can_transition_to?(to)

      update!(status: to)
    end
    self
  end

  # Changes the details together, or nothing (ActiveRecord::RecordInvalid).
  def revise!(attributes)
    with_lock do
      raise NotEditable, "an item that is #{status} cannot be edited" unless editable?

      update!(attributes.to_h.symbolize_keys.slice(*REVISABLE))
    end
    self
  end

  private

  def seller_may_sell
    errors.add(:seller, "must hold the selling right") unless seller&.selling_right?
  end
end
