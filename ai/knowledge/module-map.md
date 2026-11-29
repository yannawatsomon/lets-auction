# Module map: where each part of the app lives
Last verified: 2026-11-11 (against `main` at `5fc6720`); accounts, selling and admin rows, rights and seams 2026-11-29

## Summary

lets-auction is one Rails app made of milestone "modules". Each module owns a URL prefix, a
layout, some controllers and models, and (for now) mock data. Modules touch each other only at a
few named seams. This file records what exists today; the rules we propose for new code are in
[`docs/decision/project-structure.md`](../../docs/decision/project-structure.md).

## Details

### Modules

| Module | URLs | Controllers | Layout / CSS | Domain code | Data today |
|---|---|---|---|---|---|
| Catalog (home) | `/`, `/catalog`, `/catalog-preview` (dev) | `HomeController`, `CatalogController`, `CatalogPreviewsController`, concern `CatalogPage` | `application` / `catalog.css`, `catalog_preview.css` | `app/services/catalog/` (`Inventory`, `Filters`, `Pagination`, `Sections`) | Real lots, through bidding's feed |
| Payment | `/payment` (+ `quote`, `preview`), `/payment/qr/:reference` (+ `status`, `simulate`, `renew`, `receipt`) | `PaymentsController`, `PaymentQrsController` | `application` / `application.css` | `MockPaymentOrder`, `PaymentQuote`, `PaymentSubmission`, `MockQrPaymentStore` | One mock order; QR payments and receipts in memory (#55 mockup) |
| Selling | `/selling`, `/admin/selling/items` | `Selling::*`, `Admin::Selling::*` | `selling`, `admin` / `selling.css` | `Item`, `ItemReview`, `app/services/selling/` (`ItemReviews`, `SampleItems`, `UploadPolicy`) | Real tables `items`, `item_reviews` |
| Bidding | `/bidding/...`, `/admin/bidding/...` | `Bidding::*`, `Admin::Bidding::*` | `bidding`, `admin` / `bidding.css` | `app/services/bidding/` (incl. `Results`), `Auction*`, `Bid`, `Order`, `LotDisqualification`, `AuditLog`, `Bidding::OrderStore`, jobs in `app/jobs/bidding/`, `Bidding::AuctionChannel` | Real tables in `db/schema.rb`; rankings are computed from bids (no `lot_results` table) |
| Accounts | `/accounts/registration`, `/accounts/session`, `/accounts/identity`, `/accounts/rights`, `/admin/accounts/right_requests` | `Accounts::*`, `Admin::Accounts::*`, concern `Accounts::Authentication` | `accounts`, `admin` / `accounts.css` | `User`, `Session`, `Current`, `RightRequest`, `app/services/accounts/` (`RightRequests`, `SampleUsers`), `ThaiPhoneNumber` | Real tables `users`, `sessions`, `right_requests` |

Naming for bidding is written down in [`bidding-conventions.md`](bidding-conventions.md).

### How the modules connect

```
                    Accounts  --->  Current.user  (every module reads it)
                       |
                       |  BuyerStanding: does the account hold the bidding right?
                       v
           Selling --[ AuctionItems ]--> Bidding
     (items table)     approved items      |
                                           |
                       [ Bidding::CatalogFeed ]
                                           v
                                        Catalog   (through Catalog::Inventory)

Bidding --[ Bidding::Checkout ]--> Payment: a winner reads and pays their own order. Without an
order the payment page shows a sample. No gateway; admins can also mark an order paid.
```

| Seam | Direction | What crosses | Notes |
|---|---|---|---|
| `AuctionItems` | Selling → Bidding | Approved items of sellers who may sell | Scheduling locks them and moves them to `in_auction`; cancel or unsold moves them back; payment marks them sold |
| `BuyerStanding` | Accounts → Bidding | Whether an account may bid, and who may be invited | `may_bid?`, `eligible_users` |
| `Bidding::CatalogFeed` | Bidding → Catalog | Public lot facts only (never bid amounts, counts, participants) | `Catalog::Inventory` calls it; the newest 500 lots |
| `Bidding::Checkout` | Bidding → Payment | One order's facts, for its buyer only, and `pay!` | `OrderCheckout` loads it; paying marks the order, lot and item |
| `Current.user` | Accounts → all | The logged-in `User` (`admin?`, `bidding_right?`, `selling_right?`) | A right is a timestamp on `users` |

Inside bidding: `Bidding::OpenAuction` / `CloseAuction` run from `Auction*Job` (and a
once-a-minute `AuctionSweepJob` in production), then `Bidding::Broadcaster` pushes events to
`Bidding::AuctionChannel`. Bids go through `Bidding::PlaceEnglishBid` / `PlaceSealedBid`.
After close, admins approve results (`Bidding::Results`, `/admin/bidding/auctions/:id/results`);
each lot is offered to rank 1 for 48 hours as an `OrderStore` order, `OrderExpireJob` moves it to
the next rank, and buyers see their own outcome at `/bidding/lots/:id/result`.

### Shared platform (change with care)

`ApplicationController` (`Accounts::Authentication`, error shape), `layouts/application`,
`application.css` (generic `.topbar`, `.btn`, `.card`, used by payment, selling and
accounts), `Admin::BaseController` with `layouts/admin` and `admin.css` (the admin menu: each
admin module adds its entry), `shared/_flash`, `accounts/_nav`, `ApplicationHelper#baht`, `Baht`, `Current`, Solid
Queue, Solid Cable and the importmap/Stimulus setup. Propshaft loads every stylesheet on every
page, so scope selectors to a module (`.bidding`, `bidding-*`).

## Gotchas

These are facts about today's code, not defects to fix in one go:

- **Naming is uneven.** Payment predates the module rules (`PaymentsController`, models at the
  top level); bidding is the fullest example of them.
- **Domain code lives in different places.** Accounts, bidding, catalog and selling use
  `app/services/`; payment keeps rules in top-level `app/models/`.
- **Mock stores that hold state:** the QR payments, in memory and reset
  on server restart. Replacement steps: [`mock-data.md`](mock-data.md).
- **Home page owner.** `/` is the catalog; there is no separate landing page.

## References

- `config/routes.rb`, `docs/decision/README.md`, `ai/knowledge/mock-data.md`,
  `ai/knowledge/bidding-conventions.md`, `ai/knowledge/catalog-sections.md`,
  `ai/knowledge/selling.md`
