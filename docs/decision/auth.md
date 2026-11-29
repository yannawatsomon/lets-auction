# Authentication

**Status:** Decided (2026-11-28) · **Effort:** M · **Deadline risk:** Medium — every non-public endpoint needs it

## Context

`stack.md` lists the auth approach as open. The design draft
[`docs/design/milestone-1-api-and-database.md`](../design/milestone-1-api-and-database.md)
proposes JWT. The right choice depends on the frontend approach (also open in `stack.md`):
a separate client calling a JSON API, or Rails-rendered pages with Hotwire.

## Decisions

- **Rails 8 built-in session authentication, email and password.** What: option B below, without
  the password reset mailer for now; an admin resets passwords. Rights (bid, sell, admin) are
  checked on the server for every protected action. Why: pages are server-rendered
  (`stack.md`), and no email is sent in the first round. Trade-off: awkward for a non-browser
  client; email addresses are not verified. Alternative rejected: option A (JWT), which suits a
  separate client we don't have. Source: yannawatsomon in chat, 2026-11-28. Built 2026-11-29
  (`ai/knowledge/accounts.md`).

- **A login lasts 14 days; a new password ends every session.** What: a `sessions` row per
  browser, refused 14 days after it was made. Why: a forgotten login on a shared computer
  should not stay open for good, and a reset must lock out whoever knew the old password.
  Trade-off: people log in again every two weeks. Alternative rejected: the generator's
  permanent cookie. Source: yannawatsomon approved the PR 2 plan in chat, 2026-11-29.
- **Login and sign-up are rate limited.** What: login 10 per 3 minutes per IP and 10 per 15
  minutes per email; sign-up 10 per hour per IP. Why: slows password guessing and bulk
  accounts. Trade-off: someone can lock a victim out of logging in for 15 minutes, people
  behind one address share a limit, and the counters reset when the app restarts. Alternative
  rejected: a limit per IP only (a guesser changes address).
  Source: yannawatsomon approved the PR 2 plan in chat, 2026-11-29.
- **Passwords are at least 8 characters, display names at most 60, emails are not verified.**
  Why: no email is sent in the first round. Trade-off: an account can be made with someone
  else's address. Alternative rejected: verification by email (no provider yet).
  Source: yannawatsomon approved the PR 2 plan in chat, 2026-11-29.
- ~~**Mock records about users exist only in development and test.**~~ **Superseded
  (2026-11-29):** the last of them, the onboarding answers, were removed. Original: What:
  `OnboardingStore.available?` gates the mock onboarding answers. (The mock items it also gated
  went with the items table, and the income proofs with the bidding right.) Why: real accounts
  get ids from 1, the ids those records use, so a new user would inherit them. Trade-off: those
  pages can't be tried on the live site. Alternative rejected: starting real ids at 1000
  (`db/schema.rb` does not keep a sequence start, so a rebuilt database would collide silently).
  Source: yannawatsomon approved the PR 2 plan in chat, 2026-11-29.
- **Both mock demos on Railway end.** What: the `MOCK_BIDDING` and `MOCK_PRODUCT_ONBOARDING`
  switches are gone, and the product onboarding pages answer 404 in production. Why: real
  accounts replace the mock login. Trade-off: the team can't try those pages on the live URL
  for now. Alternative rejected: keeping a demo login beside real accounts.
  Source: yannawatsomon approved the PR 2 plan in chat, 2026-11-29.
- **Sample accounts take their password from `SAMPLE_USER_PASSWORD`.** What: development and
  test only; unset, the seed makes one up. Why: no password in a public repo. Trade-off: each
  developer sets or reads their own. Alternative rejected: a shared password in the seeds.
  Source: yannawatsomon approved the PR 2 plan in chat, 2026-11-29.

- **Sign-up says when an email already has an account.** What: the form answers "already used".
  Why: no email can be sent, so there is no other way to tell the person. Trade-off: someone can
  learn whether an address has an account, 10 tries an hour per IP. Alternative rejected: one
  vague message for every failure. Source: yannawatsomon approved the PR 3 plan in chat,
  2026-11-29.
- **An admin grants a right in the web, from the user's request.** What: approving at
  `/admin/accounts/right_requests` sets the right and writes audit rows naming the admin;
  removing a right stays a console command with its own audit row. Why: granting is the everyday
  action. Trade-off: removal still needs someone with console access. Alternative rejected: a
  user admin page with both. Source: yannawatsomon approved the design and plan in chat,
  2026-11-29.
- ~~**Granting or removing a right is done in the console and written to the audit log.**~~
  **Superseded (2026-11-29)** for granting, see the bullet above. Original: What:
  the commands in `ai/knowledge/accounts.md` add an `audit_logs` row. Why: there is no admin page
  for rights yet. Trade-off: the row is only written if the person runs both lines, and it names
  no actor. Alternative rejected: no record until the review pages exist.
  Source: yannawatsomon approved the PR 3 plan in chat, 2026-11-29.

## Options considered

- **A. JWT access + refresh tokens** (design draft). What: `/api/v1/auth/*`, short-lived access
  token, refresh tokens stored hashed in `refresh_tokens` so they can be revoked. Fits: a
  separate SPA or mobile client. Trade-off: needs a gem (e.g. `jwt`) and our own revoke/refresh
  code; more security surface to get right.
- **B. Rails 8 built-in authentication** (`bin/rails generate authentication`). What: cookie
  sessions, `has_secure_password` (bcrypt), password reset mailer. Fits: Rails views / Hotwire.
  Trade-off: awkward for non-browser clients.

Either way (proposed): role checked on every `/seller` and `/admin` request; bids and payments
require an `Idempotency-Key` header.

## Open questions

- Email provider, when email is added.
