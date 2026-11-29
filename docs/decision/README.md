# Decision log — lets-auction

What was decided and why. Worth a look before you change something it covers; if a change
contradicts a Decided entry, update or supersede that entry in the same PR. Template:
[`_template.md`](_template.md). Optional skill: `record-decision`.

Statuses: `Open` → `Decided` → `Superseded`. Only a human collaborator moves a topic to Decided.

## Index

| Topic | File | Status | Summary |
|---|---|---|---|
| Product direction | [product-direction.md](product-direction.md) | Decided | Guests browse only; one account can bid and sell, admins separate; admin checks assets once for the bidding right (no grades); admins create all auctions; real database and login before more features; lead reworks the foundation first in this repo through small PRs; Thai UI, no email yet, no deadline (2026-11-28) |
| Repo & collaboration | [repo-and-collaboration.md](repo-and-collaboration.md) | Decided | Public GitHub repo, PR flow on `main` via rulesets (PR + CI required, 0 approvals); branches `<handle>-<type>-[<issue>-]<detail>` (CI-checked), short-lived; the lead's own PRs may auto-merge (2026-11-29) |
| AI agent hub | [ai-agent-hub.md](ai-agent-hub.md) | Decided | `AGENTS.md` entry point (hard rules + read-first pages) + `ai/` hub; agents read `project.md` and `changelog.md` (Thai) first; tool files only point back; 3 own skills (`code-comments` applies to every agent), no vendored third-party skills |
| Agent boundaries | [agent-boundaries.md](agent-boundaries.md) | Decided | Agents never force-push, delete remote branches or push to `main`; Railway/GitHub settings, secrets and merges only when asked; everything else is each person's own choice; enforced via `.claude/settings.json` (Claude Code) |
| Project structure | [project-structure.md](project-structure.md) | Decided | Modules `accounts`, `selling`, `catalog`, `bidding`, `payments`, `admin`; one name per module; models hold tables, services hold rules; named seams between modules. Current map: `ai/knowledge/module-map.md` |
| Stack | [stack.md](stack.md) | Decided | Ruby on Rails 8.1 with Hotwire, PostgreSQL, GitHub Actions CI |
| Deployment | [deployment.md](deployment.md) | Decided | Railway (Singapore), auto-deploy from `main`, one PostgreSQL service, HTTPS only; backups off (creating them needs Railway's Pro plan) |
| Scope | — | Open | What lets-auction must do |
| Product catalog | [product-catalog.md](product-catalog.md) | Open | ข้อกำหนด Catalog การเชื่อมข้อมูลประมูล และข้อเสนอที่รอยืนยัน (#38, #63) |
| Scope | [scope.md](scope.md) | Open | Milestone 1 rules proposed: sealed + invite-only English auctions, admin-approved results, slip payments |
| Bidding | [bidding.md](bidding.md) | Decided | Satang `bigint` (`.00` auto-added on input), no bid count on bidder pages for sealed lots until published, encrypted bid amounts in a `text` column (no nonce), English lots end on time (no extensions), next rank pays if the winner doesn't, orders are mock for now, no new tables for now (mockup first), no deposit/KYC, no separate auditor (admins do all checking), no two-admin reveal or commitment hash, server time only, append-only bids, idempotency key required, DB-enforced one-bid-per-lot (sealed), row-lock + CAS concurrency (English), ranking by highest bid only (#27); the bidding right is asked on joining and on each bid, no grade stored (2026-11-29) |
| Product onboarding | [product-onboarding.md](product-onboarding.md) | Decided | Seller product listing + admin verification: 1-5 images, 0-2 videos, file limits, no draft status, Active Storage direct upload, orphan purge after 48h, note required on reject/request-info (#47). Since 2026-11-29 items are a table with one form at `/selling` and no files; review in the console; categories fixed |
| User onboarding | [user-onboarding.md](user-onboarding.md) | Decided, partly superseded | Onboarding steps (national ID, phone, income, 0–100 score); no OTP in M1; national ID encrypted, masked, filtered from logs. Grade gating and buyers-only rules superseded by product direction (2026-11-28); the pages gate nothing and are development and test only (2026-11-29) |
| Auth | [auth.md](auth.md) | Decided | Rails built-in session auth, email + password, no email sending yet; 14-day logins, rate limits, mock user data kept out of production, rights granted in the console with an audit row (2026-11-29) |
| Real-time & jobs | [realtime.md](realtime.md) | Open | Proposed Action Cable (Solid Cable) + Solid Queue jobs |
| License | — | Open | Public repo with no license = all rights reserved; pick one deliberately |

## Key decisions at a glance

- Repo: `github.com/yannawatsomon/lets-auction`, public (continues `we-auction`, 2026-11-11).
- Merging to `main` deploys to production (Railway), so CI must be green first. Rulesets
  require a PR and CI but no approval: anyone with Write can merge their own PR (2026-11-11).
- **Agent boundaries (the one rule not to miss):** AI agents never force-push, delete remote
  branches or push to `main`, and change Railway/GitHub settings, secrets or merge PRs only
  when a human asks (2026-11-11). Everything else (commit/push prompts, skills, workflow) is
  each collaborator's own choice. See `agent-boundaries.md`.
- Branch names: `<github-handle>-<type>-[<issue>-]<detail>`, e.g. `yannawatsomon-fix-add-db-schema`
  (2026-11-11).
- Agent-agnostic: any agent reads `AGENTS.md`; Claude Code is the confirmed primary tool.
- Files in English; Thai terms go in `ai/context/glossary.md`. Exception:
  `ai/context/project.md` and `ai/context/changelog.md` are in Thai (2026-11-28).
- Product direction: one account bids and sells, an admin grants each right, admins run every
  auction, foundation first (2026-11-28). See `product-direction.md`.

## Open questions

- ยืนยันหมวดหมู่ ตัวกรองวันเวลา สิทธิ์และกรณีพิเศษ การโหลดและอัปเดตรายการ และการจัดอันดับ Highlights → [product-catalog.md](product-catalog.md).
- Demo audience, design reference, identity and asset documents, file storage, team rules during
  the rework → `product-direction.md`. The rest of Milestone 1 scope → `scope.md` (proposed).
- Language: the design drafts in `docs/design/` (Milestone 1 API and database, user
  onboarding) are kept in Thai at the author's request (2026-11-11), against "Files in
  English". Allow Thai for design docs, or translate later?
- Which license? (public repo)
- Who reviews? (CODEOWNERS not set yet)
- Set the ruleset admin bypass to "for pull requests only" (owner only), so an agent on an admin login can't push to `main` → `agent-boundaries.md`.
- Require branches to be up to date before merging? Restrict merge methods to squash? → `repo-and-collaboration.md`.
