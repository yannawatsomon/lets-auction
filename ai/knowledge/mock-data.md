# Mock data (temporary)
Last verified: 2026-11-29

**Why:** the `bidding` milestone (#28–#37) started before `users` and `items` existed on `main`,
and was built on mock data (2026-11-11). Users are real now ([`accounts.md`](accounts.md));
items, onboarding answers, proof of income and orders are still mock.

**Rule:** mock records that point at a user id load in development and test only
(`MockData.available?`). Real accounts get ids from 1, the ids these records use, so in
production they would attach to real people. The ids belong to the sample accounts in
`db/sample_users.yml`.

**What exists:**

- `db/mock/items.yml` — fake products only (public repo). Money is satang (`min_price_cents`),
  see `docs/decision/bidding.md`.
- `AuctionItems` (`app/models/auction_items.rb`) — the one place bidding reads products from:
  product onboarding's `ProductOnboarding::Store` first (ids 201+; items approved there show
  up when building an auction), then bidding's YAML demo items. It moves store items to
  `in_auction` when an auction is scheduled and back to `approved` on cancel / unsold.
- `BuyerStanding` (`app/models/buyer_standing.rb`) — what bidding asks about a buyer:
  onboarding finished, grade (both from `OnboardingStore`) and proof of income approved
  (bidding's own mock `db/mock/bidding_income_proofs.yml`, only buyer 21, until #66).
- `Bidding::OrderStore` (`app/models/bidding/order_store.rb`) — bidding's offers/orders after
  results are approved (#36): who was offered which lot, at what amount, until when, and
  whether they paid, declined or let it expire. In memory, no table.
- `MockData` (`app/models/mock_data.rb`) — read-only `MockData.item(id)`,
  `MockData.approved_items`. Bidding code reaches items only through these and `AuctionItems`.
- **User onboarding (#16):** `OnboardingStore` (`app/models/onboarding_store.rb`) keeps
  `UserOnboarding` and `CreditAssessment` in memory, seeded from
  `db/mock/user_onboardings.yml`. Unlike `MockData` it is writable: `find` returns a copy,
  `save` validates and enforces one national ID per account, `add_assessment` only appends.
  Seeded buyers: 21 → A, 22 → B, 23 → C, 24 → D, 25 → E (all `completed`), 26 → not started.
  National IDs are fake but pass the mod 11 check.

- The public Catalog's demo listings (`Catalog::DemoLots`) hold no user ids and are separate
  (below).

**Gotchas:**

- The public Catalog has a separate read-only demo requested by the user (2026-11-11):
  `Catalog::DemoLots` returns 45 synthetic listings, enabled in production by default until
  real inventory is integrated. `CATALOG_DEMO=false` hides them outside development/test.
  The catalog shows a demo banner. This does not enable any additional mock accounts,
  auction registrations, or bid submission.

- `auctions.created_by_id` and `auction_lots.item_id` have no foreign key yet. Mock items never
  change status, so an item added to a lot stays `approved` in the YAML; the partial unique
  index `one_open_lot_per_item` is what stops it being in two unfinished lots.
- Primary keys are PostgreSQL `bigint`, not the design draft's UUIDs.
- `auction_participants.user_id` / `invited_by_id` / `revoked_by_id` have no foreign key yet.
- Store items live in memory and reset on server restart, so a lot can point at an item id the
  store no longer has; pages then show "สินค้า #<id>".
- Tests that touch grades or proof of income call `OnboardingStore.reset!` and
  `BuyerStanding.reset!` in `setup`.
- `OnboardingStore` lives in process memory: a server restart resets it, and each Puma worker
  or parallel test process has its own copy. Tests call `OnboardingStore.reset!` in `setup`.
  In development, editing any app file makes Rails reload code, which also resets the store
  to the seed, so a buyer you walked through the steps is back to "not started".
- The step 1 rate limit (`Onboarding::IdentitiesController::RATE_LIMIT_STORE`) is also an
  in-process `MemoryStore`, because the test env's cache is `:null_store` and would never
  limit. Integration tests clear it in `setup`. Move it to the shared cache with the database.

**Replacing the rest:**

1. Rights (foundation PR 3): add foreign keys `auctions.created_by_id`,
   `auction_participants.user_id` / `invited_by_id` / `revoked_by_id → users`; answer
   `BuyerStanding` from the bidding right and delete `db/mock/bidding_income_proofs.yml`.
2. Products (PR 4): add `items`, point `auction_lots.item_id` at it, turn the body of
   `AuctionItems` into `Item.approved` / `Item.find_by` (it already moves items to
   `in_auction` and back), then remove `MockData`, `ProductOnboarding::Store` and the item
   YAML.
3. Onboarding (step 2): add `user_onboardings` (national ID encrypted + digest unique) and
   `credit_assessments` (append-only), make `UserOnboarding` an ActiveRecord model, replace
   `OnboardingStore` calls (search for `OnboardingStore`).
4. Delete `db/mock/` and this file when nothing above is left.
