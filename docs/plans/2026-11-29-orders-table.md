# Winners' Orders in the Database (pull request D) Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:executing-plans to implement this plan task-by-task.

**Goal:** An offer to a winner survives a restart or a deploy, with its payment deadline and the bidders an admin took out.

**Spec:** step 5 of the order of work in [`ai/context/project.md`](../../ai/context/project.md), first half: offers and orders live in memory today, so a deploy during a payment window loses them and leaves the item stuck in `in_auction`. Rules: `docs/decision/bidding.md` ("A winner who doesn't pay loses the lot to the next rank").

## Design

- New tables `orders` (lot, buyer, seller, amount in satang, rank, offered, due, status, closed) and `lot_disqualifications` (lot, user, reason).
- `Bidding::OrderStore` keeps its methods and returns `Order` records, so the results rules, pages and their tests stay as they are.
- The database allows one order per lot and bidder, and at most one open or paid order per lot.
- Closing an order and offering the lot to the next rank happen in one transaction.

## Global Constraints

- Anti-goals: changing who is offered a lot, at what amount or until when; showing amounts before results are published; losing a tested result rule.
- No new gems, no Railway changes. Files in English except `ai/context/{project,changelog,glossary}.md`. Comments follow `.claude/skills/code-comments`.
- Branch `yannawatsomon-feat-orders-table`. Full suite: `bin/rails db:test:prepare test` in WSL.

## Decisions (the lead asked on 2026-11-29 to proceed without waiting for approval)

1. The order's amount is stored plain: an order exists only after results are published.
2. Orders held in memory at the moment of the deploy are not moved (the live site has no auction).
3. The admin's "mark paid" button stays until the payment page records payments (pull request E).

## Before merging

Nothing: two new tables.

## Review Focus

1. Two closes at once (decline with expiry, expiry twice, mark paid with decline): one wins; the lot gets at most one next offer (Task 1).
2. Approval twice, or approval while an offer exists: never two open offers on a lot (Task 1).
3. A failure while offering the next rank leaves the earlier order open, not half closed (Task 1).
4. A disqualification survives a restart and is honoured at approval (Task 1).
5. The demo seed still replaces demo auctions that now hold orders (Task 1).

---

### Task 1: the tables behind OrderStore

**Files:** create `db/migrate/20261129190000_create_orders.rb`, `app/models/{order,lot_disqualification}.rb`, `test/fixtures/{orders,lot_disqualifications}.yml` (empty), `test/services/bidding/order_store_test.rb`, `test/integration/bidding_orders_concurrency_test.rb`; modify `app/models/bidding/order_store.rb`, `app/services/bidding/results.rb`, `app/controllers/admin/bidding/results_controller.rb`, `lib/tasks/bidding_demo.rake`, `.github/workflows/ci.yml`, `test/models/database_schema_test.rb`, `test/lib/bidding_demo_seed_test.rb`, `db/schema.rb`.

- [ ] Write the failing tests: an order is a row that survives `Rails.application.reloader`; the database refuses a second open order on a lot and a second order for one bidder; a disqualification is a row; `close!` succeeds once; the schema checks; a failed next offer rolls the close back; concurrent decline and expiry make one next offer; the demo seed runs again after results were approved.
- [ ] Run: FAIL.
- [ ] Implement. `offer_next!` locks the lot row; `close!` updates only a row still awaiting payment; `decline!`, `expire!` and `mark_paid!` run in one transaction.
- [ ] Full suite PASS. Commit `feat: keep winners' orders in the database`.

### Task 2: documents

**Files:** `ai/context/changelog.md`, `ai/knowledge/{mock-data,module-map,bidding-bids,selling}.md` where they describe orders, `docs/decision/bidding.md`, `deployment.md`

- [ ] Record the change; supersede "Orders are mock data for now". Check links. Commit `docs: record orders in the database`.

## After merging

The deploy ran; `/up`, `/` and `/bidding/auctions` answer 200; the admin auction page loads.
