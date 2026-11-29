# One lot offered to one bidder at the amount they bid, due 48 hours later (docs/decision/bidding.md).
#
# Connects: belongs to the AuctionLot, the buyer and the seller. Written only through
#   Bidding::OrderStore, called by Bidding::Results; read by the result pages. Totals (premium,
#   delivery, VAT) are the payment step's job.
# Rules: one order per lot and bidder, one open or paid order per lot (unique indexes). An order is
#   made when results are approved, so its amount is no longer sealed.
class Order < ApplicationRecord
  STATUSES = %w[awaiting_payment paid expired declined].freeze

  belongs_to :lot, class_name: "AuctionLot"
  belongs_to :buyer, class_name: "User"
  belongs_to :seller, class_name: "User"

  validates :status, inclusion: { in: STATUSES }

  def awaiting_payment? = status == "awaiting_payment"

  def paid? = status == "paid"

  def due?(now = Time.current) = awaiting_payment? && now >= payment_due_at

  def auction_id = lot.auction_id
end
