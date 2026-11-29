# A bidder an admin took out of a lot before approving results, with the reason
# (docs/decision/bidding.md).
#
# Connects: written and read through Bidding::OrderStore. One per lot and bidder.
class LotDisqualification < ApplicationRecord
  belongs_to :lot, class_name: "AuctionLot"
  belongs_to :user

  validates :reason, presence: true
end
