# Mock data (temporary)
Last verified: 2026-11-29

**Why:** the first milestones were built on mock data before `users` and `items` existed. Users,
rights and items are real now ([`accounts.md`](accounts.md), [`selling.md`](selling.md)); orders,
payments and the catalog listings are still mock. No mock record points at a user any more.

**What exists:**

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

**Replacing the rest:** orders and payments get tables when the payment step builds them. Delete
this file when nothing above is left.
