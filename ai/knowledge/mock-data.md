# Mock data (temporary)
Last verified: 2026-11-29

**Why:** the first milestones were built on mock data before `users` and `items` existed. Users,
rights, items and the catalog listings are real now ([`accounts.md`](accounts.md),
[`selling.md`](selling.md), [`catalog-sections.md`](catalog-sections.md)), and so are winners'
orders; payments are still mock. No mock record points at a user any more.

**What exists:**

- Payment (#55): the sample order on `/payment` without `?order=`, made-up fee and delivery
  numbers, and QR payments and receipts in memory
  ([`payment-qr-mockup.md`](payment-qr-mockup.md)). The order a winner pays is real.

**Gotchas:**

- Primary keys are PostgreSQL `bigint`, not the design draft's UUIDs.

**Replacing the rest:** payments get tables when the payment step builds them. Delete
this file when nothing above is left.
