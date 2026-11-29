# Bidding (sealed + English)

**Status:** Decided (2026-11-21) · **Effort:** L · **Deadline risk:** High — every bidding model, endpoint, job
and test in the `bidding` milestone (#28–#37) depends on these answers

## Context

The `bidding` milestone covers both auction types from `scope.md`: first-price sealed bid and
invite-only English. Two sources describe bidding and disagree on several points:

- **Design draft**: [`docs/design/milestone-1-api-and-database.md`](../design/milestone-1-api-and-database.md)
  (2026-11-11).
- **SPEC**: a product spec (`SPEC.md` + `CLAUDE.md`) from a design session and team workshop
  (Nov 2026), shared by @guy127. It is not in the repo. It was written for a Go backend, so its
  stack choice is ignored here (`stack.md` is Decided: Rails); only its bidding rules are used.

All decisions below, including the former "Proposals" sections, were confirmed by @guy127 on
2026-11-11 and 2026-11-21 (issue #27). The 2026-11-21 pass checked each proposal against the
code already on `main` (`app/models/bid.rb`, `app/models/auction_lot.rb`,
`app/services/bidding/`, `app/jobs/bidding/`, `test/integration/bidding_*`) and found every one
of them implemented and covered by tests — so the pass confirmed them as written rather than
building anything new.

## Decisions

- **Money is an integer number of satang.** What: `bigint` columns named `*_cents` (e.g.
  `amount_cents`, `min_price_cents`), formatted as THB with two decimals in views. Input
  without decimals gets `.00` added automatically: typing `500` means 500.00 THB =
  `50000` satang; `500.5` means 500.50 THB. More than two decimals is rejected. Why: no
  rounding errors in bid comparison or fees; one rule for every money column; users can type
  whole baht. Trade-off: deviates from the draft's `numeric(14,2)`; every column and API field
  needs the unit in its name; the form/API must convert baht text to satang. Alternative
  rejected: `numeric(14,2)` (exact too, but mixing it with integer math in Ruby invites bugs).
  Source: SPEC invariant 4; confirmed by @guy127, 2026-11-11.
- **Sealed: bidders never see the bid count before results are published.** What: no
  bidder-facing page, API response or channel shows how many bids (or bidders) a sealed lot
  has, nor anyone else's amount; a bidder sees only their own bid receipt. Admin pages may
  show the count. Once the auction is `published`, bidders may see the bid count. Why: the count leaks demand and helps nobody bid honestly. Trade-off: less
  "activity" signal for bidders. Alternative rejected: SPEC's public `bid_count`. Source:
  draft; confirmed by @guy127, 2026-11-11.
- **Bid amounts are encrypted at rest in one `text` column, no nonce column.** What:
  `bids.amount_cents` is a `text` column holding Active Record Encryption ciphertext
  (`encrypts :amount_cents`, cast to integer in Ruby). Encryption applies to the whole
  attribute, so English bids are encrypted too. Ranking decrypts in Ruby (`LotCloseJob`, the
  admin results page). English bid checks use the plain `auction_lots.current_price_cents`,
  not the `bids` table. `amount_cents > 0` is a model validation, not a DB `CHECK`. No
  `nonce` column, since the commitment hash is not being built. Why: a DB dump or a stray
  query must not reveal open sealed bids; Rails ships this, no new gem; one column keeps one
  bid path for both types. Trade-off: no SQL sort, index or `CHECK` on bid amounts (ranking
  in Ruby is fine for ≤ a few hundred bids per lot); English amounts are encrypted though they
  are not secret; adding a hash later needs a migration and old bids would have none.
  Alternative rejected: plain column + DB permissions only (draft) — weaker against dumps and
  admin queries; separate encrypted column for sealed only — two amount columns and a
  NULL-one-or-the-other rule. Source: SPEC invariant 6; confirmed by @guy127, 2026-11-11
  (encryption, then `text` type over a separate column).
- **English lots end exactly at the scheduled time; no extensions.** What: every lot in an
  auction ends at the auction's `ends_at`, for both types. A bid accepted in the last second
  still counts; nothing moves the end. `auctions` and `auction_lots` have no extension columns
  and lots have no `ends_at` of their own. Why: one fixed end time keeps the catalog
  (#39/#43), the countdown and the close job simple and predictable for bidders. Trade-off:
  last-second bids ("sniping") are possible; bidders must bid before the deadline.
  Alternative rejected: 2-minute anti-sniping extension capped at +30 min (below). Source:
  @guy127 in chat, 2026-11-11.
- **A winner who doesn't pay loses the lot to the next rank, who pays their own bid.** What:
  if the winner doesn't pay within 48 hours or declines, the next rank (at or above the minimum
  price) is offered the lot and pays the amount they bid; repeat until someone pays or nobody
  is left (lot `unsold`). Why: the seller still sells without a new auction. Source: @guy127 in
  chat, 2026-11-11 (answers the open question in `scope.md`).
- *(Partly superseded 2026-11-29: offers and disqualifications are tables, see "Offers and
  disqualifications are tables" below; accounts, items and requests got tables earlier.)*
  **No new database tables or migrations for now; mockup first.** What: the team wants to work
  on the mockup and mock data before touching the database. The bidding tables already on
  `main` stay as they are (`auctions`, `auction_lots`, `auction_participants`, `bids`,
  `audit_logs`), but nothing new is added: rankings are computed from `bids` when needed
  (`AuctionLot#results`, deterministic, survives restarts) instead of a `lot_results` table (it
  reached `main` with #96 minutes before this rule; dropped again by migration
  `20261111130000_drop_lot_results`, a one-off exception approved by @guy127), and
  offers/payment state (#36) use in-memory mock data like the other milestones. Why: the other
  milestones run on mock data only, and the table structure between milestones isn't agreed.
  Trade-off: mock state is lost on restart; ranking is recomputed (fine for a few hundred bids a
  lot). Alternative rejected: converting the existing tables back to mock (large rework of
  #28–#35 for no user-visible gain). Source: @guy127 in chat, 2026-11-11.
- **Superseded (2026-11-29):** real accounts replaced the mock login, so the demo is gone (see
  `auth.md`).
  ~~**Bidding demo on Railway behind a flag and a password.**~~ What: `MOCK_BIDDING=true` plus
  `MOCK_BIDDING_PASSWORD` (≥ 12 characters) opens the mock login in production to every role
  after the visitor types the password (`POST /mock-login/unlock`, 10 tries / 15 min per IP);
  bidding pages show a "เดโม" banner; `bin/rails bidding:demo_seed` creates demo auctions. Fails
  closed (either variable missing → off). Why: the team wants to see the bidding pages on the
  real URL before real auth exists, and the product-onboarding flag only lets sellers in.
  Trade-off: anyone with the password can act as admin on production, so production holds demo
  data only while it's on; turn it off when real auth lands. Alternative rejected: a tunnel to a
  developer machine (only while that machine runs); opening admin without a password. Source:
  @guy127 in chat, 2026-11-11 (option B).
- **A winner pays their order with the mock QR.** What: `/payment?order=` for the buyer only;
  confirming the QR marks the order paid before its deadline, and the lot and item sold. The fee
  of 5%, delivery of 500 baht and VAT 7% are the sample page's numbers. Why: closes the flow with
  what exists; the class demo moves no money. Trade-off: the buyer confirms their own payment.
  Alternative rejected: an uploaded slip an admin checks (needs file storage that isn't chosen).
  Source: yannawatsomon was told these choices and had the work continue, in chat, 2026-11-29.
- **Offers and disqualifications are tables.** What: `orders` and `lot_disqualifications`, behind
  `Bidding::OrderStore`; the rules for who is offered a lot, at what amount and until when are
  unchanged. Why: a deploy during a payment window lost them and left the item in the auction.
  Trade-off: an order's amount is stored plain, which it may be once results are published.
  Alternative rejected: waiting for the payment step to design the table. Source: yannawatsomon
  told the work to continue without waiting for approval, in chat, 2026-11-29.
- ~~**Orders are mock data for now.**~~ **Superseded (2026-11-29):** see the bullet above.
  Original: What: bidding creates orders through an in-memory mock
  (like the other mock stores), not an `orders` table, until the payment milestone agrees
  the table. An order carries `lot_id`, `buyer_id`, `seller_id`, `amount_cents` (the bid),
  `rank`, `payment_due_at` and `status`; totals (premium, shipping, VAT) are the payment
  milestone's job (#45). Source: @guy127 in chat, 2026-11-11.
- ~~**English extensions stop 30 minutes after the original end.**~~ **Superseded
  (2026-11-11):** no extensions at all, see "English lots end exactly at the scheduled time".
  Original: What: the anti-sniping rule
  (a bid with ≤ 120 s left moves `ends_at` to `now() + 120 s`) applies only while the new
  `ends_at` would be ≤ `original_ends_at + 30 min`; the lot keeps `original_ends_at` for this.
  The last extension is clamped to that limit. Why: a lot must not run forever in a bidding
  war. Trade-off: a bid in the final seconds after the cap can still "snipe". Alternative
  rejected: no cap (earlier proposal); cap by number of extensions. Source: confirmed by
  @guy127, 2026-11-11.
- ~~**No deposit or KYC for now, including ฿20M+ English lots.**~~ **Superseded in part
  (2026-11-11):** no deposit still holds; KYC is replaced by buyer onboarding, see the next
  bullet and [`user-onboarding.md`](user-onboarding.md). Original: What: invite + accept is the
  only gate. Why: no collateral system exists; the admin chooses who is invited. Trade-off: a
  winner who never pays costs time (the lot passes to the next rank). Source: confirmed by
  @guy127, 2026-11-11 ("not yet"; revisit before real high-value use).
- ~~**Only onboarded buyers can join; the grade decides the participant list; no deposit.**~~
  **Superseded in part (2026-11-28):** the grade no longer decides; a user needs the bidding
  right, see [`product-direction.md`](product-direction.md). No deposit still holds. When the
  right is checked: see *The bidding right is asked on joining and again on each bid* below.
  Original: What: a buyer can register for a sealed event only after completing onboarding with grade
  A–D. The admin can invite to English lots only grade A buyers whose proof of income is
  approved. Registration (sealed) and invite + accept (English) still apply on top. No deposit.
  The grade is checked when the buyer registers or is invited, not on every bid. Why: everyone
  who can join an auction has passed onboarding. Trade-off: a buyer can't bid until onboarding
  is done. Source: eyetanamas-max, agreed with @guy127, 2026-11-11.
- **No separate auditor role; admins do all checking.** What: the roles are buyer, seller and
  admin only. Everything the SPEC gave an "auditor" (ผู้ตรวจสอบ) — viewing sealed rankings once a
  lot is closed, approving results, reading the audit log — is done by any one admin. Every such
  action is written to `audit_logs`. **Changed (2026-11-28):** buyer and seller are rights on
  one account, see [`product-direction.md`](product-direction.md); there is still no auditor.
  Why: the team has no auditor. Trade-off: no second person
  checks an admin; the audit log is the only trail. Alternative rejected: an `auditor` role or
  two-admin approval. Source: @guy127 in chat, 2026-11-11.
- **No two-admin reveal and no commitment hash.** What: one admin can view sealed rankings
  once the lot is `closed`; bid receipts carry no hash. Why: few admins; the hash only adds
  value if bidders verify it. Trade-off: one person can see sealed amounts before results
  are published; no user-verifiable proof a bid wasn't changed. Alternative rejected: SPEC
  phase 2 two-admin reveal and `sha256(...)` receipt. Source: confirmed by @guy127, 2026-11-11.

## Decisions — the bidding right (confirmed 2026-11-29)

- **The bidding right is asked on joining and again on each bid.** What: registration, invite,
  accept and every bid require it (`BuyerStanding.may_bid?`, error `bidding_right_required`);
  removing it stops the next bid, while bids already made stay and still rank. Why: an admin who
  removes a right means it to take effect at once, and the bid endpoint already asked for the
  role. Trade-off: a leader can lose the right and still win, so the admin checks before
  approving results. Alternative rejected: asking only on joining.
  Source: yannawatsomon approved the PR 3 plan in chat, 2026-11-29.
- **No grade is stored on a participant.** What: `auction_participants.grade_at_entry` is
  dropped and new audit rows carry no grade. Why: the grade decides nothing
  ([`product-direction.md`](product-direction.md)) and the live table was empty. Trade-off:
  rolling the change back needs the column again. Alternative rejected: keeping it nullable.
  Source: yannawatsomon approved the PR 3 plan in chat, 2026-11-29.

## Decisions — both auction types (confirmed 2026-11-21)

- **Server time only.** What: open/close checks use `Time.current`/the database clock, never a
  client-supplied time (`AuctionLot#accepting_bids?`). Why: a client clock can't be trusted to
  gate money. Trade-off: none found. Source: draft and SPEC agree; confirmed by @guy127,
  2026-11-21 — implemented (`app/models/auction_lot.rb`) and tested
  (`test/integration/bidding_*_test.rb`).
- **Ties go to the earliest bid.** What: rank by `amount DESC, created_at ASC, id ASC`
  (`Bid.ranking`). Why: a deterministic tiebreak with no extra column. Trade-off: none found.
  Source: draft and SPEC agree; confirmed by @guy127, 2026-11-21 — implemented
  (`app/models/bid.rb`).
- **Bids are append-only and cannot be withdrawn.** What: `before_update`/`before_destroy`
  raise `Bid::AppendOnly`; no controller action updates or deletes a bid. Why: bids are the
  evidence for every result. Trade-off: a mistaken bid can't be corrected, only outbid.
  Source: draft (append-only); SPEC (no withdrawal); confirmed by @guy127, 2026-11-21 —
  implemented (`app/models/bid.rb`).
- **Every bid needs an `Idempotency-Key` header.** What: `UNIQUE(user_id, idempotency_key)`
  (`index_bids_on_user_id_and_idempotency_key`); a repeat key returns the first response
  (`Bidding::BidRequest#replay`). Why: a retried request (flaky network, double-click) must
  never create a second bid. Trade-off: the client must generate and keep a key per attempt.
  Source: draft and SPEC agree; confirmed by @guy127, 2026-11-21 — implemented and tested
  (`app/services/bidding/bid_request.rb`, `test/integration/bidding_security_test.rb`).
- **Sellers cannot bid on their own items.** What: checked inside the bid transaction
  (`check_not_seller!`). Detecting linked accounts (same IP/device) is out of scope for this
  milestone. Why: the obvious conflict of interest; linked-account detection needs tooling the
  team doesn't have yet. Trade-off: a seller can still use a second real account undetected.
  Source: draft and SPEC; linked-account detection is SPEC phase 3; confirmed by @guy127,
  2026-11-21 — implemented (`app/services/bidding/bid_request.rb`).
- **No OTP, deposit, credit limit or per-bid tier check in this milestone.** What: the
  onboarding grade is checked once, at registration or invite (see above), so the bid endpoint
  only checks the participant status. **Changed (2026-11-28):** what is checked there becomes
  the bidding right instead of the grade, see [`product-direction.md`](product-direction.md).
  **Changed (2026-11-29):** each bid asks for the right too, see *Decisions — the bidding right*.
  Why: no SMS provider or collateral system exists yet;
  `scope.md` proposes no deposit for Milestone 1. Trade-off: no protection against a winner who
  doesn't pay (mitigated by "next rank pays" above). Alternative rejected: SPEC's OTP +
  credit-lock flow (blocked on providers and on the collateral decision). Source: draft; SPEC
  lists collateral as undecided; confirmed by @guy127, 2026-11-21 — matches what's built (no
  such checks exist in `app/services/bidding/`).
- **One endpoint for both types.** What: `POST /lots/:id/bids`
  (`app/controllers/bidding/bids_controller.rb`); the logic branches on the auction type.
  WebSocket only pushes state. Why: validation and idempotency live in one place. Trade-off:
  the controller/service needs an auction-type branch instead of two routes. Source: draft,
  `realtime.md`; confirmed by @guy127, 2026-11-21 — implemented.

## Decisions — sealed, first-price (confirmed 2026-11-21)

- **One bid per user per lot, enforced by the database.** What: partial unique index
  `one_sealed_bid_per_user` on `bids (lot_id, user_id)` where `auction_type =
  'sealed_first_price'`, not only a check in Ruby. Why: a Ruby-only check races under
  concurrent requests; the database is the backstop. Trade-off: none found. Source: draft and
  SPEC agree; confirmed by @guy127, 2026-11-21 — implemented (`db/schema.rb`) and tested
  (`test/integration/bidding_sealed_bid_test.rb`).
- **Bid amount must be ≥ the lot's minimum price.** No upper limit in this milestone (the
  SPEC's "≤ remaining credit" depends on the credit system above, which this milestone doesn't
  build). Source: draft; confirmed by @guy127, 2026-11-21 — implemented
  (`Bidding::PlaceSealedBid#check_amount!`).
- Visibility, encryption, commitment hash and admin reveal: see **Decisions — both auction
  types** and the money/encryption decisions above.

## Decisions — English, invite-only (confirmed 2026-11-21)

- **Admin invites each buyer; the buyer must accept before bidding.** Source: draft,
  `scope.md`; confirmed by @guy127, 2026-11-21 — implemented
  (`Bidding::PlaceEnglishBid#check_participant!`).
- **Fixed increment per lot.** What: the admin sets `bid_increment_cents` per lot; a bid must
  be ≥ `current_price + increment` (first bid ≥ minimum price) (`AuctionLot#next_minimum_cents`).
  Alternative rejected: tiered increments by price band (more rules, not needed for 3 lots).
  Source: draft; confirmed by @guy127, 2026-11-21 — implemented.
- **The current leader cannot bid again.** Source: draft; confirmed by @guy127, 2026-11-21 —
  implemented (`check_not_leading!`).
- ~~**Anti-sniping extension.**~~ **Superseded (2026-11-11):** no extensions, see Decisions —
  both auction types.
- **No proxy/auto-bid.** Why: keeps the bid path simple and auditable. Trade-off: a bidder must
  watch the lot themselves to stay ahead. Source: proposed here; confirmed by @guy127,
  2026-11-21 — matches what's built (no auto-bid path exists).
- **Concurrency via row lock.** What: `@lot.lock!` (`SELECT … FOR UPDATE`; PostgreSQL since
  2026-11-28, see `stack.md`) inside the bid transaction, then validate, insert the
  bid, move `current_price`/`leader_bid_id`/`bid_count` with a compare-and-set
  (`AuctionLot.where(id:, bid_count:).update_all(...)`, so two bids can never both win the same
  price), write the audit log, commit, and only then broadcast. Why: the lock plus the CAS is
  the one place a race could double-accept a bid. Trade-off: a losing concurrent bidder gets a
  `price_moved` conflict and must retry. Source: draft; confirmed by @guy127, 2026-11-21 —
  implemented and tested (`app/services/bidding/place_english_bid.rb`,
  `test/integration/bidding_security_test.rb`).
- **Visible during bidding:** current price, next minimum bid, bid count, masked leader name,
  masked bid history. Source: draft; confirmed by @guy127, 2026-11-21 — implemented
  (`app/views/bidding/lots/_english_panel.html.erb`, `Bidding::Broadcaster.masked_leader`,
  `Bidding::BidHistory`).
- **Ranking uses each bidder's highest bid only.** Source: draft; confirmed by @guy127,
  2026-11-21 — implemented (`Bid.ranking(one_per_user: true)` for English).

## Rules / examples

Bid validation order (one transaction):

| Step | Sealed | English |
|---|---|---|
| 1 | `registered` participant who holds the bidding right | `accepted` participant who holds the bidding right |
| 2 | lot `live` and `now() < auction.ends_at` | same, after `FOR UPDATE` on the lot |
| 3 | not the item's seller | not the item's seller |
| 4 | `amount >= min_price`; no previous bid (DB index backs this) | `amount >= current_price + increment` (or `>= min_price` for the first bid); not the current leader |
| 5 | insert bid + audit log, commit | insert bid, update lot + audit log, commit, broadcast |

Error codes (`{ "error": "...", "message": "<Thai>" }`): `bidding_right_required`, `not_registered`, `not_invited`,
`bidding_closed`, `own_item`, `amount_below_start`, `already_bid`, `bid_too_low`,
`already_leading`, `idempotency_conflict`.

Amount input → satang:

| Typed | Means | Stored `*_cents` |
|---|---|---|
| `500` | 500.00 THB | `50000` |
| `500.5` | 500.50 THB | `50050` |
| `1,250.75` | 1,250.75 THB | `125075` |
| `500.123` | rejected (more than two decimals) | — |

## Open questions

- **Deposit** — revisit before real ฿20M+ use (decided "not yet"). KYC is answered by
  [`user-onboarding.md`](user-onboarding.md).
- Real-time and job runtime: see `realtime.md` (proposal: Solid Queue inside Puma at first).
