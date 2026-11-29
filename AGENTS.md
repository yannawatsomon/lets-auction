# AGENTS.md — start here

For every AI coding agent and every new teammate. Tool-specific files (`CLAUDE.md`,
`.github/copilot-instructions.md`) only point here — **do not duplicate rules in them.**

## What this is

An auction website in Ruby on Rails, built as coursework about **code ownership and working
together**. It has no real users. Keep solutions simple, and leave work a teammate can own.
Product direction (Thai): [`ai/context/project.md`](ai/context/project.md). Recent changes
(Thai): [`ai/context/changelog.md`](ai/context/changelog.md) — read its newest entries after a
pull. On product direction these two and `docs/decision/` win over old issues.

## Where it stands (2026-11-30)

The whole sealed-bid flow works on the live site
(<https://lets-auction-production.up.railway.app/>).

| Works | Mock or missing |
|---|---|
| Sign up, log in, rights approved by an admin | Identity check: a name and phone, checked by nobody |
| Sellers list items, admins review them | No photos or files (storage not chosen) |
| Admins build and publish auctions; they open and close on time | English auctions, declining and overdue payment not yet tried live |
| Sealed bids (encrypted) and English bids with live updates | No email or notifications |
| Results, 48-hour offers, next rank | Payment: mock QR, no money; QRs and receipts live in memory |
| Home page stage and catalog; one look on every page (`tokens.css`) | Taking a right away is done in the console |

## How it fits together

Sign up → identity → ask for a right → admin approves → seller lists an item → admin approves it →
admin puts it in an auction and publishes → buyers register (sealed) or accept an invitation
(English) → bids → the auction closes → admin approves results → the winner pays within 48 hours,
or the next rank is offered the lot.

| Module | Owns | URLs | Code to open first |
|---|---|---|---|
| accounts | Users, sessions, identity, right requests | `/accounts/*`, `/admin/accounts/*` | `User`, `app/services/accounts/` |
| selling | Items and their review | `/selling`, `/admin/selling/*` | `Item`, `app/services/selling/` |
| bidding | Auctions, lots, bids, results, orders | `/bidding/*`, `/admin/bidding/*` | `Auction`, `app/services/bidding/` |
| catalog | Home page and `/catalog` | `/`, `/catalog` | `CatalogPage`, `app/services/catalog/` |
| payments | Payment page, mock QR, receipt | `/payment*` | `PaymentsController`, `MockQrPaymentStore` |
| admin | The admin frame; each module adds its pages | `/admin/*` | `Admin::BaseController` |

Modules reach each other only through these seams. Change one with its other side in mind.

| Seam | From → to | Carries |
|---|---|---|
| `Current.user` | accounts → all | The logged-in account (`admin?`, `bidding_right?`, `selling_right?`) |
| `BuyerStanding` | accounts → bidding | Who may bid and who may be invited |
| `AuctionItems` | selling → bidding | Approved items; moves them to `in_auction`, back, or `sold` |
| `Bidding::CatalogFeed` (via `Catalog::Inventory`) | bidding → catalog | Public lot facts, never bids |
| `Bidding::Checkout` | bidding → payments | One order, for its buyer only, and `pay!` |

Statuses: item `pending_review → approved → in_auction → sold` (also `info_requested`,
`rejected`, `withdrawn`); auction `draft → scheduled → live → awaiting_approval → published` (or
`cancelled`); order `awaiting_payment → paid | declined | expired`.

Rules live in `app/services/<module>` and the models. Money is whole satang. Server time decides
what is open. Background jobs (`app/jobs/bidding/`) run in Puma with Solid Queue
(`SOLID_QUEUE_IN_PUMA`). Shared by everyone, so change with care: `ApplicationController`,
`tokens.css` (colours, corners, type), `application.css` (top bar and generic classes),
`shared/_flash`, `shared/_fonts`, `accounts/_nav`, `catalog/_art`, `Baht`, `AuditLog`.

## Where to start next

1. Give each module an owner, who reviews changes to it.
2. Item photos: decide where files are stored (record the decision), then build the upload.
3. Payments: keep payments and receipts in tables; choose a gateway or an uploaded slip.
4. Try English auctions, declining and overdue payment on the live site.
5. Tell people what happened (item reviewed, you won): notifications or email.
6. Take a right away from an admin page.

## Run and check

Ruby version in `.ruby-version`; on Windows use WSL with the checkout in the WSL filesystem. The
app needs PostgreSQL: copy `.env.example` to `.env` first
([`ai/knowledge/database.md`](ai/knowledge/database.md); never point it at the live database).

```bash
bin/setup                        # gems, database, server
bin/rails db:seed                # sample accounts (ai/knowledge/accounts.md)
bin/rails bidding:demo_seed      # sample auctions in development
bin/rails db:test:prepare test   # what CI runs, with bin/rubocop and bin/brakeman
node --test test/javascript/*.mjs
```

## Hard rules

Reasons: [`docs/decision/agent-boundaries.md`](docs/decision/agent-boundaries.md).

- **Never force-push** (including `--force-with-lease`) and **never delete remote branches.**
  A human does these by hand, even if asked in chat.
- **Never commit secrets, tokens, `.env` files or personal data** — this repo is public.
- **Never push to `main` directly.** Open a PR; merging to `main` deploys to production.
- **Only when explicitly asked:** change Railway settings, secrets or production data; change
  GitHub settings (repo, rulesets, collaborators, secrets); merge a PR.

Everything else (when to commit, when to ask, which skills to use) is your own choice.

## Project facts

- Stack is **Ruby on Rails** (see `docs/decision/stack.md`), deployed to Railway from `main`
  (see `docs/decision/deployment.md`). Do not introduce another language, framework or build
  tool without a Decided entry.
- Branch names: `<github-handle>-<type>-[<issue>-]<detail>` (CI rejects others). Details in
  [`CONTRIBUTING.md`](CONTRIBUTING.md).
- CI runs `bin/rails db:test:prepare test`, `bin/rubocop` and `bin/brakeman`.
- Files are written in English; Thai is welcome in discussion and in `ai/context/glossary.md`,
  `ai/context/project.md` and `ai/context/changelog.md`. The pages people see are in Thai.
- A change to the flow, rules or structure that others need to know adds an entry to
  `ai/context/changelog.md` in the same PR.
- Code you write or change carries comments as described in
  [`.claude/skills/code-comments/SKILL.md`](.claude/skills/code-comments/SKILL.md). Any agent
  reads that file before editing code.

## Read when relevant

| What | Where |
|---|---|
| Decisions and their reasons | `docs/decision/` (index in `README.md`) |
| How each part works, gotchas | `ai/knowledge/` (index in `README.md`) |
| Terms (Thai/English) | `ai/context/glossary.md` |
| Procedures | `ai/playbooks/` |
| Skills | `.claude/skills/` — `code-comments`; optional: `security-review` (bidding, money, auth, input) and `record-decision` |
