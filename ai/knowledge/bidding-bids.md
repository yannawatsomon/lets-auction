# Bids table: encryption and append-only
Last verified: 2026-11-11

## Summary

`bids` (#30) holds every bid for both auction types. The amount (satang) is encrypted with
Active Record Encryption in one `text` column, and bids are append-only. Decisions:
`docs/decision/bidding.md`.

## Details

- `Bid#amount` (Integer) / `#amount=`; the column `amount_cents` holds ciphertext.
- `Bid.ranking(bids, one_per_user:)` sorts in Ruby: amount desc, `created_at` asc, id asc.
  English results use `one_per_user: true` (each bidder's best bid).
- DB rules: one sealed bid per buyer per lot (`one_sealed_bid_per_user`, partial on
  `auction_type`), `UNIQUE(user_id, idempotency_key)`, type CHECK, key length 1–200.
- `auction_lots.leader_bid_id → bids` (English leader).

## Gotchas

- **Production needs three Railway variables before bidding goes live:**
  `ACTIVE_RECORD_ENCRYPTION_PRIMARY_KEY`, `ACTIVE_RECORD_ENCRYPTION_DETERMINISTIC_KEY`,
  `ACTIVE_RECORD_ENCRYPTION_KEY_DERIVATION_SALT` (generate with `bin/rails db:encryption:init`).
  Without them saving a bid raises. A human sets them (agents don't touch Railway). Losing or
  changing the keys makes stored bids unreadable.
- Development and test use fixed, public, non-secret keys in `config/environments/*.rb`.
- Encrypted attributes are filtered from logs automatically; the `amount` **request param** is
  filtered too (`config/initializers/filter_parameter_logging.rb`, #31). Keep it that way.
- Append-only is enforced in the model (`readonly?` once saved, `before_update` /
  `before_destroy` raise). `Bid.delete_all` / `update_all` skip callbacks, so never call them.
  The app's database role should also get no `UPDATE`/`DELETE` on `bids`. That is not set up (the
  app connects as the PostgreSQL superuser), and a trigger would be lost by `schema.rb`, so the
  rule is model-only for now.
- `created_at` is written by Rails with microseconds (precision 6). The design draft makes
  `clock_timestamp()` the column default; that is not done.
- No SQL `ORDER BY amount`: the ciphertext sorts randomly. Always rank with `Bid.ranking`.

## Placing a sealed bid (#31)

- `Bidding::PlaceSealedBid` runs the checks in one transaction (registered participant who still
  holds the bidding right → open by server time → not the seller → ≥ minimum → no earlier bid →
  insert → `AuditLog`). `PlaceEnglishBid` asks for the right the same way.
- Open/closed is decided by **time**: `AuctionLot#accepting_bids?(now)` = auction and lot not
  cancelled/closed and `starts_at <= now < ends_at`. Bids work before the open/close jobs
  (#35) exist; the jobs only move statuses.
- Idempotency: `Idempotency-Key` header (JSON) or the form's hidden `idempotency_key`. Same
  buyer + key + lot + amount → the first bid again (200); same key, different lot/amount →
  409 `idempotency_conflict`.
- HTML flow: bid room `/bidding/lots/:id` → `POST …/bids/review` (saves nothing) →
  `POST …/bids`. Countdown (`bidding-countdown` Stimulus controller) uses the server time
  sent with the page, never the browser clock as truth.

## Placing an English bid (#32)

- Same endpoint (`POST /bidding/lots/:id/bids`); `Bidding::PlaceEnglishBid` when the auction is
  English. Shared bits (key, baht → satang, replay, not-the-seller) live in
  `Bidding::BidRequest`.
- Order in one transaction: `lock!` the lot → invited **and accepted** → open by server time
  (no extensions) → not the seller → not the current leader → amount ≥
  `AuctionLot#next_minimum_cents` (first bid = minimum price, then current price + increment)
  → insert → update `current_price_cents`, `leader_bid_id`, `bid_count` → audit log.
- `lock!` makes a second bid on the lot wait, so it is judged against the committed price
  (`bid_too_low`). The lot update is also a compare-and-set on `bid_count`: if the lot moved
  anyway, the bid is rolled back with `price_moved` (409).
- Error codes: `not_invited`, `bidding_closed`, `own_item`, `already_leading`, `bid_too_low`,
  `price_moved`, `idempotency_conflict`.
- Gotcha for tests: `travel_to` drops sub-seconds, so `travel_to(auction.ends_at)` can land
  just *before* the end. Use `ends_at + 1.second` to test "closed".

## Live updates (#33)

- `Bidding::AuctionChannel` (`{ channel: "Bidding::AuctionChannel", auction_id }`): admins, or
  active participants (registered sealed / accepted English). Everyone else is rejected.
  Streams: `bidding:auction:<id>` and, for buyers, `bidding:auction:<id>:user:<user_id>`.
  The channel doesn't ask for the bidding right: someone whose right was removed still sees the
  live price, and can't bid.
- `Bidding::Broadcaster` builds every message. `lot.state` on subscribe (with `server_time`);
  `bid.accepted` + `bid.outbid` (to the old leader only) after an English bid **commits**;
  `lot_closed` / `result_published` are ready for #35 / #36. Sealed auctions get no bid events
  and their `lot.state` has no price or count. Leaders are masked as "ผู้ประมูล N" (position in
  the participant list).
- `ApplicationCable::Connection` identifies the account of the live session named by the signed
  `session_id` cookie (`accounts.md`); anyone else is anonymous.
- Gotcha: when building an `HTTP_COOKIE` header by hand, `CGI.escape` the value.

## English live room (#34)

- `bidding/lots/_english_panel` renders the current state; the `bidding-live-lot` Stimulus
  controller (`app/javascript/controllers/bidding_live_lot_controller.js`) subscribes to
  `Bidding::AuctionChannel` and updates price, next minimum, count, masked leader, "you're
  leading" / outbid, closed state, and reloads the history fragment after each `bid.accepted`.
  On reconnect the channel re-sends `lot.state`, so the page catches up.
- "Am I leading?" works without user ids on the socket: the page gets the viewer's own masked
  label (`BidHistory#viewer_label`) and compares it with the broadcast leader.
- History: `GET /bidding/lots/:id/bids` (`LotsController#history`), English only, invited or
  admin, newest first, 20 per page, HTML fragment or JSON. Sealed lots → 404.
- `@rails/actioncable` is pinned from the Rails gem's own `actioncable.esm.js` (no npm, no gem).
- The bid form stays in the page while you lead (hidden), so it can reappear when you're outbid.
- No browser/system tests yet (`test/system/` doesn't exist); the JS is checked by
  `node --check` only. Try it by hand: two browsers, two invited buyers, one English lot.

## Opening, closing and ranking (#35)

- `Auction#schedule!` enqueues `Bidding::AuctionOpenJob` at `starts_at` and
  `Bidding::AuctionCloseJob` at `ends_at`. A job that runs early re-enqueues itself for the right
  time; one for a cancelled/missing auction does nothing.
- `Bidding::OpenAuction` → auction and lots `live`, broadcasts `lot.state`.
  `Bidding::CloseAuction` → every open lot closes together (no extensions): a lot with bids →
  `closed`, no bids → `unsold` and the product back to `approved`; auction →
  `awaiting_approval`; `lot.closed` broadcast after commit. Both are idempotent and audit-logged.
- Ranking is **not stored**: `AuctionLot#results` computes it from `bids` with `Bid.ranking`
  (English: each bidder's best), rank 1 = would-be winner. No `lot_results` table (created by
  #96, dropped by `20261111130000_drop_lot_results`). Offers and disqualifications are tables
  (`orders`, `lot_disqualifications`) since 2026-11-29.
- Safety net: `bidding_auction_sweep` in `config/recurring.yml` (production, every minute)
  runs `Bidding::AuctionSweepJob` for anything due.
- `Result#amount_cents` reads the amount through the bid; it stays encrypted in `bids`.
- Bids never wait for these jobs: `AuctionLot#accepting_bids?` checks server time itself, and
  a lot that the job has closed refuses bids too.
- **Production needs a job runner:** set `SOLID_QUEUE_IN_PUMA=1` on Railway (or run a separate
  worker) or nothing opens/closes and the sweep never runs. A human sets it (agents don't touch
  Railway); see `docs/decision/realtime.md`.

## Security review (#37, 2026-11-11)

Checked against `.claude/skills/security-review` over all bidding code.

- Fixed in #37: per-buyer rate limit on bid review/create (30/min, `429 rate_limited`);
  admin and participation actions now audit-logged (`BiddingAudit`: auction
  created/updated/scheduled/cancelled, lot added/removed, participant
  invited/revoked/registered/accepted); length limits on auction description (2000) and cancel
  reason (500).
- Tests: `bidding_security_test.rb` (secrecy sweep over every bidding page as guest, buyer,
  seller and admin + feed, socket state, audit log, log filter; XSS escaping; rate limit; and a
  self-test proving the leak detector fires), `bidding_concurrency_test.rb` (real separate DB
  connections, no shared test transaction), `bidding_audit_test.rb`.
- Open, not bidding-only (for the team): append-only for `bids` / `audit_logs` is model-only
  (`REVOKE UPDATE, DELETE` is not applied). Registration/accept aren't rate-limited (low risk:
  one row per buyer per auction). HTTPS-only and secure cookies are on since 2026-11-29.
- Winner doesn't pay → next rank: tested with #36 (`test/services/bidding/results_test.rb`).

## Results, offers and next rank (#36)

- Admin: `/admin/bidding/auctions/:id/results` (mockup A3) only once the auction is
  `awaiting_approval` / `published`; opening it is audit-logged. Disqualify a bidder before
  approval (reason required) → `Bidding::Results.disqualify!`. Approve → `Results.approve!`:
  auction `published`, each closed lot offered to its best non-disqualified rank at **their own
  bid**, due in 48 h, `OrderExpireJob` at the deadline, `auction.result_published` broadcast.
- Buyer: `/bidding/lots/:id/result` (mockup B6): 403 `not_revealed` until published; then the
  offer (amount, deadline, decline button, link to `/payment?order=`) or "not won" with own rank and
  the total number of bidders (allowed after publishing). Never another buyer's sealed amount.
- Decline (`POST /bidding/orders/:id/decline`, own offer only) or expiry (job or the sweep) →
  next rank is offered; nobody left → lot `unsold`, product back to `approved`. Admin "mark
  paid" (mock until payment records real payments) → lot and product `sold`.
- **Offers are orders:** `Order` (`orders`) and `LotDisqualification`, read and written only
  through `Bidding::OrderStore`; `reset!` clears both for tests. Fields: lot, buyer, seller,
  `amount_cents` (plain: made after publishing), rank, `payment_due_at`, status, `closed_at`.
  One open or paid order per lot; `close!` wins once; closing and offering the next rank share a
  transaction. Payment (#45) reads an order to build totals.

## Audit log (shared)

`audit_logs` / `AuditLog.record!(action:, entity:, actor:, data:)` is append-only and meant for
every milestone. `data` is **plain text**: store ids and public facts, never sealed amounts,
national IDs or slips.

## References

- `app/models/bid.rb`, `db/migrate/20261111100000_create_bids.rb`, `test/models/bid_test.rb`
