module Bidding
  # Real auction lots for the product catalog, in the shape `Catalog::Filters#sections` and
  # `catalog/_card` take, plus a link to the lot's page.
  #
  # Connects: Catalog::Inventory calls it; items come through AuctionItems.
  #   See ai/knowledge/bidding-conventions.md.
  # Rules: only public facts leave bidding: titles, category, type, times, the seller's minimum
  #   price and the page link. Never bid amounts, bid counts or participants (bidding.md: sealed
  #   bids stay secret until results are published). The newest LIMIT lots are listed.
  class CatalogFeed
    Lot = Data.define(:id, :name, :category, :auction_type, :starts_at, :ends_at, :min_price_cents, :detail_path)

    VISIBLE_STATUSES = %w[scheduled live awaiting_approval published].freeze
    UNCATEGORISED = "อื่นๆ"
    LIMIT = 500

    # viewer: the logged-in user or nil. Sealed auctions are public once published by the admin;
    # English (invite-only) lots show only to invited buyers and admins, like their pages.
    def self.call(viewer: nil, limit: LIMIT) = new(viewer, limit).lots

    def initialize(viewer, limit)
      @viewer = viewer
      @limit = limit
    end

    def lots
      rows = AuctionLot.joins(:auction).includes(:auction)
        .where(auctions: { status: VISIBLE_STATUSES })
        .where.not(status: "cancelled")
        .order(id: :desc).limit(@limit)
      shown = rows.select { |lot| visible?(lot.auction) }
      items = AuctionItems.find_all(shown.map(&:item_id)) # one query, not one per lot
      shown.map { |lot| to_catalog(lot, items[lot.item_id]) }
    end

    private

    def visible?(auction)
      return true if auction.sealed_first_price?
      return true if @viewer&.admin?

      invited_auction_ids.include?(auction.id)
    end

    def invited_auction_ids
      @invited_auction_ids ||= if @viewer
        AuctionParticipant.where(user_id: @viewer.id).where.not(status: "revoked").pluck(:auction_id).to_set
      else
        Set.new
      end
    end

    def to_catalog(lot, item)
      Lot.new(
        id: lot.id,
        name: item&.title || "สินค้า ##{lot.item_id}",
        category: item&.category.presence || UNCATEGORISED,
        auction_type: lot.auction.auction_type,
        starts_at: lot.auction.starts_at,
        ends_at: lot.auction.ends_at,
        min_price_cents: lot.min_price_cents,
        detail_path: Rails.application.routes.url_helpers.bidding_lot_path(lot)
      )
    end
  end
end
