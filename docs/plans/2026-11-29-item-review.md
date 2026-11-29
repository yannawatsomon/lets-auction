# Item Review in the Admin Pages (pull request B) Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** An admin reviews items in the web, and the seller sees the result and the reason.

**Architecture:** Decisions are rows in `item_reviews`, made through `Selling::ItemReviews`, which locks the item and refuses a stale page. Admin pages sit under `/admin/selling/items` in the shared admin layout.

**Tech Stack:** Rails 8.1, PostgreSQL, Hotwire, Minitest.

**Spec:** [`docs/specs/2026-11-29-rights-and-item-review-design.md`](../specs/2026-11-29-rights-and-item-review-design.md), section "Pull request B".

## Global Constraints

- Anti-goal: a rule that holds today stops holding (item status moves, seller sees only their own items, an auction takes only approved items of sellers who may sell). Rewrite a test's setup, never drop a rule that still applies.
- The contact channel stays hidden from admin pages (`product-onboarding.md`).
- Every new page needs a login; admin pages answer 404 to everyone but admins.
- Thai pages with text in `config/locales/selling.th.yml` (menu text with the other menu keys). Files in English except `ai/context/{project,changelog,glossary}.md`.
- Names: `selling` module; admin pages `Admin::Selling::*`, `app/views/admin/selling/`. Inside `module Admin`, call the services as `::Selling::...`.
- No new gems. No Railway setting changes. Comments follow `.claude/skills/code-comments`.
- Branch `yannawatsomon-feat-item-review`, cut from `main` after pull request A merged. Never push to `main`.
- Run commands in WSL. Full suite: `bin/rails db:test:prepare test`.

## Decisions (the lead asked on 2026-11-29 to proceed without waiting for approval)

1. The review column is `item_reviews.decision` (`approved`, `rejected`, `info_requested`), because `action` means something else in a Rails request.
2. The queue is ordered by how long an item has waited (`updated_at`, then id) and shows 50.
3. Approving an item whose seller lost the selling right is allowed, with a warning on the page; no auction is offered it (existing rule).
4. A note is at most 1000 characters.
5. The seller sees the note of the latest review on the list and the edit page.

## Before merging

Nothing. The migrations add a column with a default and a new table.

## Review Focus

1. The seller edits or withdraws while an admin decides: the decision is refused with a Thai message, never applied to text the admin didn't see (Task 1).
2. Two admins, or a double click: one decision, one review row, one audit row (Task 1).
3. A guest, a non-admin and a seller on every admin URL; a forged status, admin or seller changes nothing (Task 2).
4. A missing, blank or garbled `lock_version`, a null byte or an array in the note, a missing item: a Thai message or 404, never a 500 (Tasks 1 and 2).
5. Everything that writes items still works with optimistic locking on: seller edit, withdraw, resubmit, scheduling, cancelling and closing an auction (Task 1, full suite).

---

### Task 1: reviews and their rules

**Files:**
- Create: `db/migrate/20261129180000_create_item_reviews.rb`, `app/models/item_review.rb`, `app/services/selling/item_reviews.rb`, `test/fixtures/item_reviews.yml` (empty)
- Modify: `app/models/item.rb`, `app/models/user.rb` (comment only), `config/locales/selling.th.yml`, `.github/workflows/ci.yml`, `db/schema.rb`
- Test: `test/services/selling/item_reviews_test.rb`, `test/integration/selling_review_concurrency_test.rb`, `test/models/database_schema_test.rb`

**Interfaces:**
- Produces: `ItemReview` (`DECISIONS = %w[approved rejected info_requested]`, append-only, `belongs_to :item`, `belongs_to :admin`); `Item#reviews`, `Item#latest_review`;
  `Selling::ItemReviews.decide!(item_id, admin:, decision:, note: nil, lock_version:)` → `ItemReview`; `.waiting` (relation, pending_review, longest waiting first); `.waiting_count`; raises `Selling::ItemReviews::Error` with a Thai message.

- [ ] **Step 1: Write the failing tests.**

```ruby
test "approving moves the item, records who and writes an audit row"   # action "item.approved", actor admin, data item_review_id
test "rejecting and asking for more need a note of at most 1000 characters"
test "a note counts a line break once and drops null bytes"
test "only an item waiting for review is decided"
test "a decision from a page opened before the seller's edit is refused"
test "a missing or garbled lock_version is refused"                    # nil, "", "abc", "1.5"
test "only an admin decides; an unknown decision or item is refused"
test "reviews are never changed or deleted"
test "an approved item of a seller without the right is offered to no auction"
# concurrency (use_transactional_tests = false)
test "a decision waits for the seller's edit in progress and is then refused"
test "two decisions at once leave one review"
test "a withdrawal and an approval at once: the item and its reviews agree"
```

  `database_schema_test.rb`: checks `item_reviews_decision_valid`, `item_reviews_note_unless_approved`; foreign keys `item_id → items`, `admin_id → users`; `items.lock_version` defaults to 0.
- [ ] **Step 2: Run** the new files — expect FAIL (`uninitialized constant`).
- [ ] **Step 3: Migration:** `items.lock_version` integer not null default 0; `item_reviews` (item references not null, admin references `users` not null, `decision` string not null, `note` text, `created_at`), the two checks, index `[item_id, created_at]`.
- [ ] **Step 4: Implement.** `decide!` locks the item, refuses unless `pending_review` and `lock_version` equals the item's, then `transition!`, review row and audit row in one transaction. CI's production table check gains `ItemReview`.
- [ ] **Step 5: Run** the full suite — PASS.
- [ ] **Step 6: Commit** `feat: record item reviews and their rules`.

### Task 2: the admin pages

**Files:**
- Create: `app/controllers/admin/selling/items_controller.rb`, `app/views/admin/selling/items/{index,show}.html.erb`
- Modify: `config/routes.rb`, `app/views/layouts/admin.html.erb`, `config/locales/{selling,accounts}.th.yml`, `app/assets/stylesheets/admin.css`
- Test: `test/integration/admin/selling/items_test.rb`

**Interfaces:** routes `admin_selling_items_path`, `admin_selling_item_path`, `{approve,reject,request_info}_admin_selling_item_path` (POST; params `lock_version`, `note`).

- [ ] **Step 1: Write the failing tests.**

```ruby
test "everyone but an admin gets 404"                         # guest, seller, bidder; nothing changes
test "lists items waiting for review, longest waiting first"
test "the item page shows the details and the seller, never the contact channel"
test "approve, reject and ask for more work from the page"    # each: status, notice, leaves the queue
test "a decision without a note, or on a stale page, shows a message and changes nothing"
test "a decided item shows its history and no buttons"
test "a warning says when the seller no longer holds the right"
test "the admin menu counts the items waiting"
```

- [ ] **Step 2: Run** — expect FAIL (no route).
- [ ] **Step 3: Implement.** The show page carries `lock_version` as a hidden field in each decision form. A refusal redirects back to the item page.
- [ ] **Step 4: Run** the full suite — PASS.
- [ ] **Step 5: Commit** `feat: review items in the admin pages`.

### Task 3: the seller sees the note

**Files:**
- Modify: `app/controllers/selling/items_controller.rb`, `app/views/selling/items/{index,edit}.html.erb`, `config/locales/selling.th.yml`, `app/assets/stylesheets/selling.css`
- Test: `test/integration/selling/items_test.rb`

- [ ] **Step 1: Write the failing tests** "the seller reads the latest note on the list and the edit page" (also after resubmitting; another seller never sees it) and "an approved item shows no old note".
- [ ] **Step 2: Run** — expect FAIL.
- [ ] **Step 3: Implement** with `includes(:reviews)` on the list.
- [ ] **Step 4: Run** the full suite — PASS.
- [ ] **Step 5: Commit** `feat: show sellers the review note`.

### Task 4: documents

**Files:** `ai/context/{changelog,project}.md`, `ai/knowledge/{selling,module-map}.md`, `docs/decision/{product-onboarding,README}.md`

- [ ] **Step 1: Write.** Changelog entry in Thai; `selling.md` replaces the console review commands with the pages; record that notifications wait (supersede, don't delete).
- [ ] **Step 2: Verify** links resolve and no document still says items are approved in the console.
- [ ] **Step 3: Commit** `docs: record item review in the web`.

## After merging

The deploy ran; `/up`, `/` and `/bidding/auctions` answer 200; the admin item review page loads; `/admin/selling/items` answers 404 to a guest.
