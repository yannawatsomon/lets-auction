# Winners Pay Their Order (pull request E) Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:executing-plans to implement this plan task-by-task.

**Goal:** A winner opens the payment page for their own order, pays it with the mock QR, and the order, lot and item become paid and sold.

**Spec:** step 5 of the order of work in [`ai/context/project.md`](../../ai/context/project.md), second half. Coursework: no gateway, no real money.

## Design

- `Bidding::Checkout` is the seam: the facts of an order for its buyer, and `pay!`.
- `/payment?order=:id` shows that order: the winning bid, the buyer fee of 5%, delivery of 500 baht and VAT 7%, as the page computes today. Without `order` the public sample stays as it is.
- A QR made for an order carries the order id. Only the buyer can open, renew or confirm it.
- Confirming a paid QR settles the order first, inside the QR store's lock; if the order can't be paid, the QR fails with the reason.

| Choice | Options | Picked |
|---|---|---|
| How to pay | The mock QR already on the page / uploaded slip an admin checks | The mock QR: it exists, and uploads need file storage that isn't chosen |
| Link | A query on `/payment` / new order pages | The query: one page, the public sample unchanged |

## Global Constraints

- Anti-goals: paying another person's order; paying one that expired, was declined or is past its deadline; changing a result rule; losing a tested payment behaviour.
- No new gems, no Railway changes, no JavaScript behaviour change. Files in English except `ai/context/{project,changelog,glossary}.md`. Comments follow `.claude/skills/code-comments`.
- Branch `yannawatsomon-feat-winner-payment`. Full suite: `bin/rails db:test:prepare test` in WSL.

## Decisions (the lead asked on 2026-11-29 to proceed without waiting for approval)

1. The mock QR's "paid" button marks a real order paid on the live site: no money moves, and the page says so.
2. Fee 5%, delivery 500 baht and VAT 7% are the sample page's numbers, now applied to real orders.
3. The other payment methods stay a notice. The admin's "mark paid" stays.
4. Payments and receipts stay in memory; the order is what lasts.

## Before merging

Nothing: no migration.

## Review Focus

1. A guest, another buyer, an admin and a garbled `order` on every payment URL: login or 404, nothing changes.
2. An order that expired, was declined, was paid, or is past its deadline can't be paid, including through a QR made earlier.
3. Two QRs for one order, a repeated event, a wrong amount: the order is paid once or not at all.
4. The amount always comes from the order, never the request.
5. The public sample page and its QR flow behave as before.

---

### Task 1: pay an order

**Files:** create `app/services/bidding/checkout.rb`, `test/integration/winner_payment_test.rb`; modify `app/services/bidding/results.rb`, `app/models/mock_payment_order.rb`, `app/models/mock_qr_payment_store.rb`, `app/controllers/{payments,payment_qrs}_controller.rb`, `app/views/payments/show.html.erb`, `app/views/payment_qrs/{show,receipt}.html.erb`, `app/views/bidding/results/show.html.erb`.

- [ ] Write the failing tests for the five Review Focus lines and the happy path.
- [ ] Run: FAIL. Implement. Full suite PASS. Commit `feat: let winners pay their order`.

### Task 2: documents

**Files:** `ai/context/{changelog,project}.md`, `ai/knowledge/{payment-qr-mockup,module-map,bidding-bids,mock-data}.md`, `docs/decision/{bidding,scope}.md` as they describe payment.

- [ ] Record the link between results and payment; supersede, never delete. Check links. Commit `docs: record winners paying their order`.

## After merging

The deploy ran; `/up`, `/`, `/payment` and `/bidding/auctions` answer 200; `/payment?order=1` sends a guest to log in.
