# Mock data (temporary)
Last verified: 2026-11-29

**Why:** the first milestones were built on mock data before `users` and `items` existed. Users,
rights, items and the catalog listings are real now ([`accounts.md`](accounts.md),
[`selling.md`](selling.md), [`catalog-sections.md`](catalog-sections.md)); orders and payments are
still mock. No mock record points at a user any more.

**What exists:**

- `Bidding::OrderStore` (`app/models/bidding/order_store.rb`): bidding's offers and orders after
  results are approved (#36): who was offered which lot, at what amount, until when, and whether
  they paid, declined or let it expire. In memory, no table.
- Payment (#55): one mock order, and QR payments and receipts in memory
  ([`payment-qr-mockup.md`](payment-qr-mockup.md)).

**Gotchas:**

- Primary keys are PostgreSQL `bigint`, not the design draft's UUIDs.

**Replacing the rest:** orders and payments get tables when the payment step builds them. Delete
this file when nothing above is left.
