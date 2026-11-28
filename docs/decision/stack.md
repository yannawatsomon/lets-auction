# Stack

**Status:** Decided · **Effort:** M · **Deadline risk:** Medium — scope still open

## Context

The earlier `we-auction` repo kept the stack open (2026-11-10). On 2026-11-11 the project was
scaffolded as a Rails app in this repo (`lets-auction`).

## Decisions

- **Ruby on Rails.** What: Ruby 4.0.5 (`.ruby-version`), Rails 8.1 (`Gemfile.lock`), Minitest,
  importmap, RuboCop, Brakeman, SQLite in development/test. Why: user chose Rails and ran
  `rails new` (2026-11-11). Trade-off: Ruby/Rails knowledge needed by every collaborator;
  Windows contributors need WSL. Alternative rejected: staying stack-agnostic (blocked all
  implementation). Source: user action, 2026-11-11 — *a collaborator should confirm this
  entry, since Decided is a human call.* **Changed (2026-11-28):** SQLite is replaced by
  PostgreSQL, see below.
- **PostgreSQL in development, test and production.** What: the `pg` gem replaces `sqlite3`;
  production runs a Railway PostgreSQL service. Why: real row locks for concurrent bids, rights
  on the bids table can be restricted, data survives deploys, and the Milestone 1 design draft
  assumes it. Trade-off: everyone who runs the app installs PostgreSQL, and the Railway service
  costs money by usage. Alternative rejected: SQLite on a Railway volume (one instance only, no
  row locks). Source: yannawatsomon in chat, 2026-11-28. In the code since foundation PR 1.
- ~~**Development and test databases are on Railway, separate from production.**~~
  **Superseded (2026-11-29):** one service holds them all, see the next bullet. What: a second
  PostgreSQL service reached over its public address; the URL is a local secret, never
  committed. CI uses its own database. Why: nothing to install beyond the app itself. Trade-off:
  needs a network connection, tests run slower, and traffic to the service costs money.
  Alternative rejected: PostgreSQL in a local Docker container, or installed in WSL. Source:
  yannawatsomon in chat, 2026-11-28.
- **One PostgreSQL service for the live site, development and test.** What: the production Railway
  PostgreSQL service also holds each developer's databases (`lets_auction_dev_<handle>`,
  `lets_auction_test_<handle>`), reached over its public address; the URL is a local secret. The
  app refuses a development or test database whose name lacks `_dev` or `_test`. CI uses its own
  database. Why: one service to run and pay for. Trade-off: the URL carries the server's
  administrator password, so whoever holds `.env` can read, change or delete live data;
  development load and mistakes reach the live server; the name rule only covers this app, not
  other database tools. Alternative rejected: a second PostgreSQL service for development. Source:
  yannawatsomon in chat, 2026-11-29.
- **Rails views with Hotwire; no separate frontend.** What: server-rendered pages, importmap,
  Stimulus and Action Cable. A JavaScript library for the 2.5D or 3D landing page may be loaded
  for that page. Why: one application and one thing for the team to learn. Trade-off: fewer
  ready-made 3D tools than a JavaScript framework. Alternative rejected: a separate frontend such
  as React with a JSON API. Source: yannawatsomon in chat, 2026-11-28.
- **CI is GitHub Actions** (`.github/workflows/ci.yml`): scan_ruby, scan_js, lint, test. The
  generated `system-test` job was removed because `test/system/` does not exist; re-add it
  with the first system test. Source: PR "Fix CI: add db/schema.rb, drop system-test job".

## Open questions

- Real-time bidding mechanism (`realtime.md`).
- A CSS framework such as Tailwind, or plain stylesheets (decide with the design reference).
