# Database
Last verified: 2026-11-29 (PostgreSQL 18 on Railway, from WSL)

## Summary

The app runs on PostgreSQL everywhere (`docs/decision/stack.md`). Development and test read their
URLs from a git-ignored `.env`. A guard stops Rails when those URLs could point at the wrong
database.

## Details

### Where the databases are

| Used by | Server | Databases |
|---|---|---|
| Live site | the Railway `Postgres` service | `railway`, plus `lets_auction_cache`, `lets_auction_queue`, `lets_auction_cable` |
| A developer | that same service, or any PostgreSQL of your own | `lets_auction_dev_<handle>`, `lets_auction_test_<handle>` |
| CI | a throwaway server inside the job | created by the job |

Parallel test runs add copies of the test database ending in `_0`, `_1` and so on.

### Connect a checkout

1. `cp .env.example .env`
2. Set `DEV_DATABASE_URL` and `TEST_DATABASE_URL`. Change only your own `.env`.
3. `bundle install`, then `bin/rails db:prepare` and `bin/rails db:seed` (the sample accounts,
   [`accounts.md`](accounts.md)).

A server of your own (installed or in a container) is the safest source: nothing on it matters to
anyone else.

The shared Railway server takes a URL from the project lead. That URL carries the server's
administrator password: **whoever holds it can read, change or delete the live data.** A separate,
limited database role for developers is not set up.

For the lead: the `Postgres` service has no `DATABASE_PUBLIC_URL`. Take its `DATABASE_URL`, replace
the private `*.railway.internal` host and port with the public TCP proxy address (service
Settings, Networking), and change the database name at the end.

### The guard

`config/database_guard.rb`, run by `config/initializers/database_guard.rb` in development and test,
before anything connects:

- `DATABASE_URL` and `PRIMARY_DATABASE_URL` must be unset, because Rails would apply them over
  `config/database.yml`.
- Development needs `DEV_DATABASE_URL`, whose database name carries `_dev`. Test needs
  `TEST_DATABASE_URL`, whose name carries `_test`.
- The two must not be one database.
- A URL's query may hold only `sslmode`, `sslrootcert` and `connect_timeout`, because Rails applies
  query options over the host, port and database name.
- Messages never show a URL.

It covers Rails commands only. `psql` and other tools connect to whatever you give them.

### Tests

- `bin/rails test` prepares and **erases** the test database.
- Against a server far away the suite takes minutes (about 140 seconds from Thailand to
  Singapore, 467 tests, two workers). Run the files you are changing; CI runs everything.
- `PARALLEL_WORKERS=2` in `.env` keeps the number of connections low.

### Production

- Reads `APP_DATABASE_URL`; the cache, queue and cable URLs are derived from it
  (`config/database.yml`).
- `bin/docker-entrypoint` runs `db:prepare` on boot. CI runs the same step on its own server.
- Without `APP_DATABASE_URL` the app can't connect, so its health check fails and Railway keeps
  the previous deployment.
- Backups: off on 2026-11-28 (`docs/decision/deployment.md`).

## Gotchas

- A failed statement aborts the whole PostgreSQL transaction. A test that expects one to fail
  wraps it in `transaction(requires_new: true)`.
- Rows with equal sort keys come back in any order. End the `order` of a paged or limited list
  with `id`.
- The query cache answers a repeated query inside a test with the first result; use
  `ActiveRecord::Base.uncached` when polling for what another connection did.
- Append-only on `bids` is enforced by the model only (`bidding-bids.md`).

## References

- `docs/decision/stack.md`, `docs/decision/deployment.md`
- `docs/specs/2026-11-28-foundation-design.md`
