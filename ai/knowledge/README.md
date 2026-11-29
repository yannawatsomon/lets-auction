# Knowledge base

Reusable notes about how things work in this project: conventions, gotchas, integration
details, links to external docs. One topic per file, e.g. `selling.md`. How the modules fit
together is in [`../../AGENTS.md`](../../AGENTS.md).

- [Accounts](accounts.md): sign-up and login, sample accounts, making the first admin.
- [Selling](selling.md): items, their status rules and the admin's review.
- [Bidding: names and boundaries](bidding-conventions.md): how bidding code is named, and what it
  gives the catalog.
- [Bids and results](bidding-bids.md): encryption, placing bids, live updates, closing, offers.
- [Catalog](catalog.md): the home page and `/catalog`.
- [Payment QR mockup](payment-qr-mockup.md): paying a winner's order, and what is not real.
- [Database](database.md): connecting to PostgreSQL, the safety guard, tests and production.
- [Rails on WSL](rails-wsl-gotchas.md) and [CI package mirror](ci-package-mirror.md): setup traps.

Template:

```markdown
# <Topic>
Last verified: YYYY-MM-DD

## Summary
## Details
## Gotchas
## References
```
