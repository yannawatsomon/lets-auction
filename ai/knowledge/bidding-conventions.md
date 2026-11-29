# Bidding milestone: names and boundaries
Last verified: 2026-11-30

## Summary

Everything the bidding milestone (#27–#37) adds to the web app is named `bidding`, so it
can't clash with other milestones (catalog, selling, user onboarding, payment).

## Details

| Kind | Bidding uses | Example |
|---|---|---|
| URLs | `/bidding/...` (buyers), `/admin/bidding/...` (admins) | `/bidding/auctions/5`, `/admin/bidding/auctions/new` |
| Route helpers | `bidding_*`, `admin_bidding_*` | `bidding_auction_path`, `admin_bidding_auction_lots_path` |
| Controllers | `Bidding::`, `Admin::Bidding::` (base: `Admin::Bidding::BaseController`, under the shared `Admin::BaseController`) | `Bidding::InvitationsController` |
| Views | `app/views/bidding/`, `app/views/admin/bidding/` | |
| Layouts | `bidding` (buyers), the shared `admin` layout for admin pages | `<body class="bidding">` |
| CSS | `app/assets/stylesheets/bidding.css`; colours from `tokens.css`; classes `bidding-<block>`, `bidding-<block>--<modifier>`, `bidding-<block>__<part>` | `bidding-btn bidding-btn--primary` |
| Helpers | `BiddingHelper`, methods `bidding_*` (Rails shares helpers across all views) | `bidding_baht(cents)`, `bidding_time(t)` |
| Flash partial | `bidding/_flash` | |

Shared domain models keep plain names because other milestones read them: `Auction`,
`AuctionLot`, `AuctionParticipant`, `Baht`, `AuctionItems`. The catalog (#63) reuses
`Auction.auction_types` and can reuse `BiddingHelper::TYPE_LABELS` for display labels.

## Feeding the catalog

`Bidding::CatalogFeed.call(viewer: current_user)` (`app/services/bidding/catalog_feed.rb`)
returns the newest 500 auction lots with `id`, `name`, `category`, `auction_type`, `starts_at`,
`ends_at`, `min_price_cents` (public, for Highlights) and `detail_path` (the lot page,
`/bidding/lots/:id`). The catalog reaches it through `Catalog::Inventory`.

- Shown: lots of sealed auctions that are `scheduled`, `live`, `awaiting_approval` or
  `published`; English lots only to admins and invited buyers (their pages are 404 otherwise).
- Never shown: drafts, cancelled auctions or lots, bid amounts, bid counts, participants.
- Lot ids are bidding's own.
- Times are the auction's: lots never extend (`bidding.md`).

## Gotchas

- `application.css` (the `.site-bar` top bar, and the generic `.btn`, `.card`… from #28) and
  `shared/_flash` / `ApplicationHelper#baht` are **shared**: selling and payment build on them.
  Bidding pages use only the top bar from it (the rest is `bidding.css`); don't delete or rename them.
- Colours, corners and type come from `tokens.css`. Change a colour there, not in `bidding.css`.

- Propshaft's `stylesheet_link_tag :app` loads **every** file in `app/assets/stylesheets` on
  **every** page. Never put unscoped selectors (`body`, `.card`, `.btn`, `:root`) in
  `bidding.css`; scope under `.bidding` or prefix with `bidding-`.
- Login belongs to the accounts module (`accounts.md`); an admin who logs in lands on
  `/admin/bidding/auctions`. Bidding layouts show `accounts/_nav`.

## References

- `docs/decision/bidding.md`, `ai/knowledge/accounts.md`
