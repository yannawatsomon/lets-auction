# Foundation rework (step 1): design

**Status:** approved by the project lead (yannawatsomon, in chat, 2026-11-28)

## Intent

Every later step needs shared, persistent data. Today users, buyer standing, items, offers and
QR payments live in YAML files or process memory, each module has its own mock store, and the
production SQLite files are lost on every deploy. This step puts one database, real accounts and
real items underneath the modules.

Decisions this builds on: [`product-direction.md`](../decision/product-direction.md),
[`stack.md`](../decision/stack.md), [`auth.md`](../decision/auth.md),
[`project-structure.md`](../decision/project-structure.md).

## Goals

- PostgreSQL in development, test, CI and production.
- A person can sign up, log in and log out. No mock login anywhere.
- One account holds rights (bid, sell); admins are separate accounts.
- Items are database rows that selling and bidding share (the catalog joins in step 4).
- `main` passes CI and the site starts after every merge.

## Non-goals

- Identity and asset verification pages and admin review queues (step 2).
- File uploads and item review (step 3; file storage is undecided).
- Catalog showing real lots, item detail page (step 4). Payment (step 5). Landing page design.
- Email of any kind.

## Anti-goals

- Losing a tested bidding rule (concurrency, sealed secrecy, append-only bids, own-item block).
- Any real personal data, password, key or database URL in this public repo.
- A development machine or a test run connected to the production database (preparing the test
  database erases it).
- A default or seeded admin password in production.

## Constraints

- Merging to `main` deploys. A PR that needs a Railway change lists it, and it is done before
  the merge. Railway settings change only when the lead asks.
- Production holds no data worth keeping (no volume), so migrations may be replaced and no data
  is moved.
- Ruby comes from `.ruby-version`. Comments follow the `code-comments` skill.

## Approaches

| Choice | Options | Picked |
|---|---|---|
| How to rework | In this repo, carrying rules and tests / a new app | In this repo |
| How to land it | Small PRs into `main` / one long branch | Small PRs |
| Order inside step 1 | Database first / accounts first | Database first, so accounts and items are built once, on PostgreSQL |

## Design: four pull requests, in order

### PR 1: PostgreSQL

- Replace `sqlite3` with `pg`. `config/database.yml` for development and test; production reads
  `APP_DATABASE_URL` (changed while planning: Rails applies `DATABASE_URL` by itself, so setting
  it early would stop today's app). Solid Cache, Queue and Cable stay on their own databases on
  the same server.
- Development and test use a second Railway PostgreSQL service, never the production one, over
  its public TCP address. Region: Singapore, close to the developers. Each person's URL sits in a
  git-ignored local file; `.env.example` shows placeholders (`.gitignore` ignores `/.env*`
  today, so the example needs an exception, and the file needs something to load it). Development
  and test use different
  database names, with a per-person suffix so people sharing the server don't collide. The app
  refuses to run tests when the test URL is missing. CI keeps its own PostgreSQL service.
- CI test job gets a PostgreSQL service. `Dockerfile` installs the PostgreSQL client libraries.
- Replace the old migrations with one baseline for the five existing tables.
- Run the concurrency tests against real row locks.
- README and `ai/knowledge/` say how to connect a local checkout to the development database.
- Railway, before merging: add the PostgreSQL service, set `/up` as health check, set the
  database variables, confirm the three `ACTIVE_RECORD_ENCRYPTION_*` variables exist.
- Done when: CI is green on PostgreSQL and the deployed site starts.

### PR 2: accounts and login

- `users`: email (unique), password digest, display name, `admin`, `bidding_right_at`,
  `selling_right_at`. Identity data stays out until step 2.
- Rails 8 session authentication without the password reset mailer, under the `accounts`
  module. Thai pages for sign-up, login and logout. Rate-limit login and sign-up.
- `Current.user` is the logged-in user. Remove mock login, `MockSessionsController`, the
  `MOCK_PRODUCT_ONBOARDING` and `MOCK_BIDDING*` switches and `db/mock/users.yml`.
- Until PR 3, `User` answers `buyer?` and `seller?` from the two rights, so existing checks keep
  working.
- Development and test seeds create sample users with the ids the remaining mock data refers to
  (demo items, onboarding answers). Pages cope with a mock record whose user doesn't exist, as
  in production. The first production admin is created by hand in the Railway console; nothing
  in git creates one.
- Done when: sign-up, login and logout work and no code reads a mock user.

### PR 3: rights instead of roles and grades

- Replace `buyer?` and `seller?` checks with "has the bidding right" and "has the selling right".
  Admin checks use `admin`.
- `BuyerStanding` answers from the bidding right; remove grade gating and the mock income
  proofs. Keep the own-item block and "checked at registration or invite".
- Add foreign keys from bidding tables to `users`.
- Until step 2 builds the review pages, rights are granted in seeds (development) or the console
  (production).
- The old 4-step onboarding pages stay reachable for signed-in users and gate nothing.
- Done when: a user with the right can register and bid, one without it can't, and tests cover
  both.

### PR 4: items

- `items`: seller, title, description, category, minimum price in satang, status. Status rules
  carry over from `ProductOnboarding::Item`.
- The `selling` module replaces `ProductOnboarding::*` pages. `AuctionItems` reads the table;
  remove `ProductOnboarding::Store`, `MockData` and `db/mock/items.yml`.
- Items have no files yet. Upload pages are removed until storage is decided, so the rule of 1 to
  5 images per item (`product-onboarding.md`) is not enforced until step 3 restores it.
- Done when: a seller creates an item, it survives a restart, and an approved one (set by seed
  or console) can be put in an auction.

## Still mock after step 1

Onboarding answers (step 2), item files (step 3), catalog listings (step 4), offers, orders and
payments (step 5). `ai/knowledge/mock-data.md` is updated in each PR.

## Each PR also

Updates `ai/context/changelog.md` and the module map, and moves or rewrites the tests for the
rules it touches.

## Left to the builder

Table indexes, file and class names inside the module rules, page layout using today's styles,
and how the extra databases for cache, queue and cable are configured.

## Needed from the lead

- Ruby from `.ruby-version` installed in WSL.
- Agreement from the Railway account owner for the cost of two database services and of traffic
  to the development one.
- Before the production database is created: keep the app in US West, or move app and database
  to Singapore (moving a database later causes downtime). The production database goes in the
  app's region.
- Before step 2: which documents prove identity and assets. Before step 3: file storage.
