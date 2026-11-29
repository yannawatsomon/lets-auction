# Mock data (temporary)
Last verified: 2026-11-29

**Why:** the first milestones were built on mock data before `users` and `items` existed. Users
and items are real now ([`accounts.md`](accounts.md), [`selling.md`](selling.md)); onboarding
answers, orders, payments and the catalog listings are still mock.

**Rule:** mock records that point at a user id load in development and test only
(`OnboardingStore.available?`). Real accounts get ids from 1, the ids these records use, so in
production they would attach to real people. The ids belong to the sample accounts in
`db/sample_users.yml`.

**What exists:**

- **User onboarding (#16):** `OnboardingStore` (`app/models/onboarding_store.rb`) keeps
  `UserOnboarding` and `CreditAssessment` in memory, seeded from
  `db/mock/user_onboardings.yml`: `find` returns a copy, `save` validates and enforces one
  national ID per account, `add_assessment` only appends. Seeded buyers: 21 → A, 22 → B, 23 → C,
  24 → D, 25 → E (all `completed`), 26 → not started. National IDs are fake but pass the mod 11
  check. The pages gate nothing: bidding asks for the account's right instead.
- `Bidding::OrderStore` (`app/models/bidding/order_store.rb`): bidding's offers and orders after
  results are approved (#36): who was offered which lot, at what amount, until when, and whether
  they paid, declined or let it expire. In memory, no table.
- Payment (#55): one mock order, and QR payments and receipts in memory
  ([`payment-qr-mockup.md`](payment-qr-mockup.md)).
- The public Catalog's demo listings (`Catalog::DemoLots`) hold no user ids and are separate
  (below).

**Gotchas:**

- The public Catalog has a separate read-only demo requested by the user (2026-11-11):
  `Catalog::DemoLots` returns 45 synthetic listings, enabled in production by default until
  real inventory is integrated. `CATALOG_DEMO=false` hides them outside development/test.
  The catalog shows a demo banner. This does not enable any additional mock accounts,
  auction registrations, or bid submission.
- Primary keys are PostgreSQL `bigint`, not the design draft's UUIDs.
- `OnboardingStore` lives in process memory: a server restart resets it, and each Puma worker
  or parallel test process has its own copy. Tests call `OnboardingStore.reset!` in `setup`.
  In development, editing any app file makes Rails reload code, which also resets the store
  to the seed, so a buyer you walked through the steps is back to "not started".
- The step 1 rate limit (`Onboarding::IdentitiesController::RATE_LIMIT_STORE`) is also an
  in-process `MemoryStore`, because the test env's cache is `:null_store` and would never
  limit. Integration tests clear it in `setup`. Move it to the shared cache with the database.

**Replacing the rest:**

1. Onboarding (step 2): add `user_onboardings` (national ID encrypted + digest unique) and
   `credit_assessments` (append-only), make `UserOnboarding` an ActiveRecord model, replace
   `OnboardingStore` calls (search for `OnboardingStore`).
2. Orders and payments: tables when the payment milestone agrees them.
3. Delete `db/mock/` and this file when nothing above is left.
