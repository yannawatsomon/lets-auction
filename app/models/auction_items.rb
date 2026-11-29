# The one place bidding reads items from (docs/decision/project-structure.md: modules reach each
# other through a named seam).
#
# Connects: Item. Used by Auction, AuctionLot#item, the admin auction pages and the bidding
#   services.
# Rules: only an approved item whose seller still holds the selling right is offered to an auction.
#   Scheduling moves it to in_auction; a cancelled auction or an unsold lot moves it back; payment
#   marks it sold.
module AuctionItems
  module_function

  # Items an admin may put in an auction, oldest first.
  def approved
    Item.approved.joins(:seller).where.not(users: { selling_right_at: nil }).includes(:seller).order(:id)
  end

  def find(id) = Item.find_by(id:)

  # The items with these ids, by id, for pages that list many lots.
  def find_all(ids) = Item.where(id: ids).index_by(&:id)

  def offerable?(item) = item.present? && item.approved? && item.seller.selling_right?

  def seller(item) = item&.seller

  # The items with these ids, by id, locked until the surrounding transaction ends, so none can
  # change while an auction is judged. Always locked in id order.
  def locked(ids) = Item.where(id: ids).order(:id).lock.includes(:seller).index_by(&:id)

  # Raises Item::InvalidTransition unless the item is approved, so an auction can't take an item
  # that changed meanwhile.
  def mark_in_auction!(item) = item.transition!(:in_auction)

  def release!(item) = leave_auction(item, :approved)

  def mark_sold!(item) = leave_auction(item, :sold)

  # Only an item that is in an auction moves; anything else is left alone.
  def leave_auction(item, to)
    item&.with_lock { item.transition!(to) if item.in_auction? }
  end
end
