# Who may bid (docs/decision/product-direction.md): the account holds the bidding right. The one
# place bidding asks, so identity and asset verification (foundation step 2) changes only this.
#
# Connects: AuctionParticipant, Bidding::PlaceSealedBid, Bidding::PlaceEnglishBid, the bidding
#   pages and layout; reads User#bidding_right?.
# Rules: an admin account holds no right (User).
module BuyerStanding
  module_function

  def may_bid?(user) = user.present? && user.bidding_right?

  # Everyone an admin could invite, before an auction's own exclusions.
  def eligible_users = User.where(admin: false).where.not(bidding_right_at: nil)
end
