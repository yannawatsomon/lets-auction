# Deployment

**Status:** Decided · **Effort:** S · **Deadline risk:** Medium — database backups are off

## Context

The app needs a public URL. The owner already connected the repo to Railway.

## Decisions

- **Railway deploys automatically from `main`.** What: every push/merge to `main` triggers a
  Railway build (Docker, using the repo `Dockerfile`) and deploy. Why: user-configured
  (2026-11-11). Trade-off: merging a PR = shipping to production, so `main` must stay
  releasable. Alternative rejected: manual deploys. Source: user statement, 2026-11-11.
- **`main` is protected and CI must pass before merge**, so a red build cannot be merged and
  deployed. See `repo-and-collaboration.md`.
- **App and database run in Singapore, with `/up` as the health check.** What: the app service
  moved from US West; a deployment replaces the running one only after `/up` answers. Why: close
  to the developers, and a broken release stays offline. Trade-off: none recorded. Alternative
  rejected: staying in US West. Source: yannawatsomon in chat, 2026-11-28.
- **The app service sets `PORT=80`.** What: a Railway variable. Why: the container listens on 80
  (Thruster in front of Puma) and Railway sends its health check to `PORT`; without it a
  deployment failed the check (2026-11-28) and passed once it was set. Trade-off: a recreated
  service needs the variable again. Alternative rejected: removing the health check. Source:
  yannawatsomon in chat, 2026-11-29.
- **Production is HTTPS only.** What: `config.assume_ssl` and `config.force_ssl` are on, with
  `/up` excluded from the redirect. Why: passwords and the login cookie now travel to the
  site; Railway ends TLS in front of the app. Trade-off: the app can't be served over plain
  HTTP. Alternative rejected: leaving both off.
  Source: yannawatsomon approved the PR 2 plan in chat, 2026-11-29.
- **The visitor's address comes from Railway's `X-Real-IP` header.** What:
  `config.x.client_ip_header`, used by the accounts rate limits and the session rows. Why: the
  live log showed `request.remote_ip` giving proxy addresses (2026-11-29), which would make
  every visitor share one limit; Railway documents this header for the client's address.
  Trade-off: it is only as honest as the proxy, so it must be cleared on any other host.
  Alternative rejected: listing Railway's proxy ranges as trusted (not published, may change).
  Source: found by the branch review of PR 2 and checked against Railway's documentation,
  2026-11-29; to be confirmed by the lead in the pull request.
- The generator's Kamal config (`config/deploy.yml`, `.kamal/`) is not the deploy path; Railway
  is. Leave it alone unless Kamal is adopted deliberately.

## Rules / examples

- The first production admin was created by hand in the service console (2026-11-29).
- A failed check on `main` leaves the deployment SKIPPED, and Railway does not deploy it after
  the check is rerun: choose "Deploy commit" on that entry (seen 2026-11-29,
  `ai/knowledge/ci-package-mirror.md`). Check that a merge really deployed.
- Secrets (`SECRET_KEY_BASE`, `APP_DATABASE_URL`, ...) are Railway variables, never committed.
  `config/master.key` is git-ignored and stays that way.
- ~~Optional Railway variable `MOCK_PRODUCT_ONBOARDING=true` shows the mock product-onboarding
  pages in production.~~ **Superseded (2026-11-29):** real accounts replaced the mock login, see
  `auth.md`.
- Catalog demo listings are temporarily enabled by default at the user's request
  (2026-11-11). Set `CATALOG_DEMO=false` to hide them. This controls read-only synthetic
  catalog inventory only, not login, admin access, or bidding. See `product-catalog.md`.
- ~~Optional bidding demo (`MOCK_BIDDING=true` and `MOCK_BIDDING_PASSWORD`).~~ **Superseded
  (2026-11-29):** real accounts replaced the mock login, see `auth.md`. Bidding in production
  still needs `ACTIVE_RECORD_ENCRYPTION_PRIMARY_KEY`,
  `ACTIVE_RECORD_ENCRYPTION_DETERMINISTIC_KEY`, `ACTIVE_RECORD_ENCRYPTION_KEY_DERIVATION_SALT`
  (bids) and `SOLID_QUEUE_IN_PUMA=1` (auctions open and close on time).
- The app connects through `APP_DATABASE_URL`. `bin/docker-entrypoint` runs `db:prepare` on every
  boot: it builds the tables, and the cache, queue and cable databases beside the main one, when
  they are missing. CI runs the same step on its own server. Don't set `DATABASE_URL` on the app:
  Rails would apply it over the URL in `config/database.yml`.

## Open questions

- Railway "Wait for CI" for the GitHub trigger: enabled? (The `main` rulesets already block
  merging red PRs, but the admin bypass, currently `always`, would still allow a direct push
  that deploys.) Checked 2026-11-28: "Wait for CI" is on.
- Database backups are off, and sign-up is public, so real data is already arriving. On 2026-11-29
  Railway's Backups tab asked for the Pro plan to create one. Upgrade, or dump the database by
  hand: not decided.
- Items are real since the items table, so an admin can build a real auction. Before one is
  scheduled the app service needs the three `ACTIVE_RECORD_ENCRYPTION_*` variables (not set on
  2026-11-28; a bid fails without them) and `SOLID_QUEUE_IN_PUMA=1`, and the database needs
  backups.
- A second Railway project also deploys `main`. Its deployment failed after the PostgreSQL
  change (2026-11-29), probably because it has no `APP_DATABASE_URL`. Its owner should
  disconnect or delete it.
- Custom domain, staging environment, rollback procedure.
