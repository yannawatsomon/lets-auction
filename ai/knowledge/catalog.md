# Catalog and home page
Last verified: 2026-11-30

## Summary

`/` and `/catalog` list the lots of real auctions. `/` opens with a stage of the highlighted lots
and shows one row per status; `/catalog` lists them in full with load more. Decisions:
`docs/decision/product-catalog.md`.

## Where the lots come from

`Catalog::Inventory.call(viewer:, now:)` asks `Bidding::CatalogFeed`: sealed lots for everyone,
English lots only for admins and invited buyers, the newest 500, and never bid amounts, bid counts
or sellers. A provider raises `Catalog::InventoryUnavailable` for a passing outage; the page then
answers 503 with a retry.

## Parts

| Part | Where |
|---|---|
| Page, header, stage, card, drawings | `app/views/catalog/` |
| Loading for `/`, `/catalog` and the development preview | `CatalogPage` (controller concern) |
| Rules | `app/services/catalog/` (`Filters`, `Sections`, `Highlights`, `Pagination`) |
| Scripts | `catalog_refresh`, `catalog_carousel`, `catalog_image` and `catalog_detail` controllers, `lib/catalog_refresh_loop.js` |
| Style | `catalog.css`, `catalog_preview.css`, scoped to the catalog |

## Rules

- Sections are decided by server time: ongoing (`starts_at <= now < ends_at`), upcoming, ended.
- Filters are GET fields `q`, `category`, `status`, `auction_type`, `date_field`, `from`, `to`.
  Times are Thai local and inclusive; search is a literal substring. Invalid input answers 422
  with field errors. The category list comes from every visible lot, not the filtered ones.
- The home page shows three cards per status (two up to 900px, one up to 600px). "ดูเพิ่มเติม"
  opens `/catalog` with that status and the same filters.
- Load more: `ongoing_page`, `upcoming_page`, `ended_page` from 1 to 100, 12 lots a page, added up.
- The stage holds ongoing lots only, highest starting price first, ties by lot id, five at most.
  When it is empty it links to the auctions and the rights page.
- Every 30 seconds while visible, the page replaces each "results" region (stage and lists). It
  keeps the filters, the scroll position and the chosen slide, waits while a dialog is open or
  focus is inside a region, and keeps the old results with a retry when the request fails.
- Items have no photos yet: each category has a drawing (`catalog/_art`,
  `CatalogHelper::ART_KEYS`), captioned as an illustration.

## Tests

`include UsesCatalogDemoLots` swaps in 45 sample lots at a fixed time
(`test/support/catalog_demo_lots.rb`). Script tests: `node --test test/javascript/*.mjs`. A test
that sets `Rails.env = "production"` must first call
`Rails.application.reload_routes_unless_loaded`, or later tests get production routes.
