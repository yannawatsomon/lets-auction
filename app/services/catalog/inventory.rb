# Where the catalog gets its lots (ai/knowledge/catalog.md): the lots of
# real auctions, through bidding's public feed.
#
# Connects: CatalogPage calls it; Bidding::CatalogFeed decides what the viewer may see. Tests of
#   the catalog replace it with sample lots (test/support/catalog_demo_lots.rb).
# Rules: a lot answers id, name, category, auction_type, starts_at, ends_at, min_price_cents and
#   detail_path, and carries nothing about bids or sellers. Raise Catalog::InventoryUnavailable
#   for a passing outage.
module Catalog
  module Inventory
    def self.call(viewer:, now:) = Bidding::CatalogFeed.call(viewer:)
  end
end
