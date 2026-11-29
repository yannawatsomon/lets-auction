# Rights Instead of Roles and Grades (foundation PR 3) Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** A user with the bidding right can register and bid, one without it can't, and no code decides anything from a role or a credit grade.

**Architecture:** `User#bidding_right?` and `#selling_right?` replace `buyer?` and `seller?`. `BuyerStanding` stays the one place bidding asks who may bid, and answers from the right, so step 2 changes only that module. The grade column goes, the bidding tables get foreign keys to `users`, and the old onboarding pages stop gating anything.

**Tech Stack:** Rails 8.1, PostgreSQL, Hotwire, Minitest.

**Spec:** [`docs/specs/2026-11-28-foundation-design.md`](../specs/2026-11-28-foundation-design.md), section "PR 3: rights instead of roles and grades".

## Global Constraints

- "Replace `buyer?` and `seller?` checks with 'has the bidding right' and 'has the selling right'. Admin checks use `admin`."
- "`BuyerStanding` answers from the bidding right; remove grade gating and the mock income proofs. Keep the own-item block and 'checked at registration or invite'."
- "Add foreign keys from bidding tables to `users`."
- "Until step 2 builds the review pages, rights are granted in seeds (development) or the console (production)."
- Anti-goal: losing a tested bidding rule (concurrency, sealed secrecy, append-only bids, own-item block). Rewrite a test's setup, never drop its rule.
- No new tables, pages or gems. Items stay mock until PR 4.
- User-facing text is Thai, written where the surrounding view keeps its text. Files in English except `ai/context/{project,changelog,glossary}.md`. Comments follow `.claude/skills/code-comments` (read it before editing).
- Branch: `yannawatsomon-feat-bidding-user-rights`. Never push to `main`.
- Run commands in WSL. Full suite: `bin/rails db:test:prepare test`. Never point development or tests at the `railway` database.

## Decisions for the lead (confirm when approving this plan)

1. **The `grade_at_entry` column is dropped**, and the grade leaves the audit data of new rows. The live table was empty on 2026-11-29. (Rejected: keeping it nullable, a column nothing writes.)
2. **Onboarding pages: signed-in non-admins, in development and test only; the live site answers 404.** This narrows the spec's "stay reachable for signed-in users": sign-up is public, and opening the pages live would let anyone type a national ID into unencrypted process memory. Step 2 brings them back on real tables. (Rejected: following the spec word for word.)
3. **The right is checked at registration, invite and accept, and again on each bid, as the role is today.** Removing someone's right stops their next bid at once; bids already made stay and still rank. (Rejected: only at entry, which would let a removed user keep bidding.)
4. **The console command that grants or removes a right also writes an audit log row.** Documentation only, no new code.
5. **PR 2 leftovers:** fix the three small ones here (a misnamed test, a misleading `/up` comment, the undocumented sign-up trade-off). Leave two for later: a console password reset doesn't close open WebSockets, and sign-up doesn't return to the page the guest came from.

## Before merging

No Railway setting changes. One read-only check in the app service console (the lead, or an agent the lead asks):

```bash
bin/rails runner 'puts [AuctionParticipant, Bid].map(&:count).inspect; puts Auction.where.not(created_by_id: User.select(:id)).count + AuditLog.where.not(actor_id: nil).where.not(actor_id: User.select(:id)).count'
```

It must print `[0, 0]` and `0`. Anything else: stop, the migrations would fail or lose data. Auto-merge stays off until this has passed.

## Review Focus

1. Right removed after joining: the pages stop saying "joined", show no bid form, the bid is refused with a message about the right, and earlier bids stay (Task 2).
2. One account with both rights, own item in the auction: refused at registration and invite, absent from the invite list (Task 2).
3. A public sign-up with no rights on the live site: sees why it can't join, can't reach the onboarding or selling pages (Tasks 2 and 4).
4. A development database holding demo bids for users that don't exist: the new foreign keys fail to migrate, and the changelog must give the way out (Tasks 3 and 5).
5. Deleting a user who has bid or created an auction: the database refuses, so the trail survives (Task 3).

---

### Task 1: ask for rights, not roles

**Files:**
- Modify: `app/models/user.rb`, `app/models/auction_participant.rb`, `app/models/product_onboarding/item.rb`, `app/services/bidding/place_{sealed,english}_bid.rb`, `app/controllers/onboarding/base_controller.rb`, `app/controllers/product_onboarding/{items,uploads}_controller.rb`, `app/views/product_onboarding/items/index.html.erb`, `app/views/layouts/bidding.html.erb`
- Test: `test/models/{user,onboarding_store}_test.rb`, `test/integration/accounts/registration_test.rb`, `test/services/accounts/sample_users_test.rb`

**Interfaces:**
- Produces: `User#bidding_right?` → `bidding_right_at.present?`; `User#selling_right?` → `selling_right_at.present?`. `buyer?` and `seller?` no longer exist.

- [ ] **Step 1: Rewrite the tests** to the new names: in `user_test.rb` the test becomes "timestamps answer bidding_right? and selling_right?" (nil → both false; each timestamp → its own method true; both at once allowed); the other files assert the new methods.
- [ ] **Step 2: Run** `bin/rails test test/models/user_test.rb test/models/onboarding_store_test.rb test/integration/accounts/registration_test.rb test/services/accounts` — expect FAIL (`undefined method 'bidding_right?'`).
- [ ] **Step 3: Rename** in `User` and replace every `buyer?` with `bidding_right?` and `seller?` with `selling_right?` in the files above. Behaviour does not change in this task.
- [ ] **Step 4: Check** `grep -rnE "\b(buyer|seller)\?" app lib test config` prints nothing; run the full suite — PASS.
- [ ] **Step 5: Commit** `refactor: ask for the bidding and selling rights instead of roles`.

### Task 2: the bidding right replaces the grade

**Files:**
- Create: `db/migrate/20261129120000_drop_grade_from_auction_participants.rb`
- Modify: `app/models/{buyer_standing,auction_participant,mock_data,user_onboarding}.rb`, `app/services/bidding/place_{sealed,english}_bid.rb`, `app/controllers/bidding/registrations_controller.rb`, `app/controllers/admin/bidding/invitations_controller.rb`, `app/views/layouts/bidding.html.erb`, `app/views/bidding/auctions/show.html.erb`, `app/views/bidding/lots/{show,_english_panel}.html.erb`, `app/views/admin/bidding/auctions/show.html.erb`, `lib/tasks/bidding_demo.rake`, `db/schema.rb` (generated)
- Delete: `db/mock/bidding_income_proofs.yml`
- Test: `test/models/{auction_participant,mock_data_boundary}_test.rb`, `test/services/bidding/*_test.rb`, `test/integration/bidding_*_test.rb`, `test/channels/bidding/auction_channel_test.rb`, `test/integration/onboarding/confirmation_test.rb` (drop its `BuyerStanding.onboarded?` line)

**Interfaces:**
- Consumes: `User#bidding_right?`.
- Produces: `BuyerStanding.may_bid?(user)` → Boolean, false for nil; `BuyerStanding.eligible_users` → relation of non-admins holding the right. Nothing else remains in the module. Error code `bidding_right_required` (403).

- [ ] **Step 1: Write the failing tests** (they replace the grade and proof tests):

```ruby
# test/models/auction_participant_test.rb — "without the right" means user(25).update!(bidding_right_at: nil)
test "sealed: any user with the right registers, onboarded or not"   # 21..26, including 26
test "sealed: no right, a seller without it and an admin are refused" # bidding_right_required, no rows
test "english: invite needs the right"                                # bidding_right_required
test "an invited user whose right was removed can't accept"           # bidding_right_required
test "the invite list is the users with the right, not yet invited"   # without 25 → [21,22,23,24,26]; no admin
test "one account with both rights can't join its own item's auction"
  # give the lot's seller the right: register! and invite! raise own_item; invitable_users leaves them out
test "removing the right keeps the participant row"                   # still registered
# test/services/bidding/place_sealed_bid_test.rb
test "removing the right stops the next bid"
  # registered, right removed → bidding_right_required, message has "ยังไม่ได้ยื่นซอง", no Bid
# test/services/bidding/place_english_bid_test.rb
test "a leader who loses the right keeps the bid and can't raise it"
  # bid, remove right, another outbids, first tries again → bidding_right_required; their Bid still exists
# test/integration/bidding_participation_test.rb
test "sealed: a user without the right sees why and gets the code in JSON"
  # .bidding-notice--warn /ยังไม่มีสิทธิ์ประมูล/, no registration form
  # body == { "error" => "bidding_right_required", "message" => "บัญชีนี้ยังไม่มีสิทธิ์ประมูล ติดต่อแอดมิน" }
test "after the right is removed the pages stop offering to bid"
  # auction page: no "คุณเข้าร่วมงานนี้แล้ว"; sealed and English lot pages: warn notice, no amount field
test "admin can't invite a user without the right"                    # flash /สิทธิ์ประมูล/, no row
```

In every listed test file remove the `OnboardingStore` / `BuyerStanding` setup (`reset!`, `add_assessment`, `approve_income_proof!`): sample users 21–26 already hold the right. In `mock_data_boundary_test.rb` the production test drops the proof and grade lines, asserts the remaining stores are empty and `may_bid?` is false for a user without the right.

- [ ] **Step 2: Run** `bin/rails test test/models/auction_participant_test.rb test/services/bidding test/integration/bidding_participation_test.rb` — expect FAIL on the new assertions.
- [ ] **Step 3: `BuyerStanding`** becomes `may_bid?` and `eligible_users` only (`user.present? && user.bidding_right?`; `User.where(admin: false).where.not(bidding_right_at: nil)`). Delete the proofs file and the grade comments that pointed here.
- [ ] **Step 4: `AuctionParticipant`.** Replace `check_buyer!` and `check_grade!` with one private `check_may_join!(auction, user)`: `bidding_right_required` unless `may_bid?`, then `own_item` as today. Used by `register!`, `invite!`, `accept!`, `ineligibility`. `invitable_users` starts from `eligible_users.order(:id)` and, as today, excludes every participant not revoked and the lots' sellers. Remove every `grade_at_entry`, here and in the two controllers' audit data. Migration: `remove_column :auction_participants, :grade_at_entry, :string, null: false`; run `bin/rails db:migrate`.
- [ ] **Step 5: Bid services.** In `check_participant!`, keep today's participant check and message first, then raise `bidding_right_required` unless `may_bid?`: "บัญชีนี้ไม่มีสิทธิ์ประมูล ยังไม่ได้ยื่นซอง" (sealed) or "… ยังไม่ได้ยื่นราคา" (English).
- [ ] **Step 6: Views.** Layout: nav links ask `may_bid?`; remove the grade pill. Auction page: a signed-in user without the right gets "ยังเข้าร่วมไม่ได้ · <ineligibility message>" before the registered and invited branches (a revoked participant keeps its own message); the eligible notice loses the grade. Sealed lot: after the receipt and guest branches, no right → "บัญชีนี้ไม่มีสิทธิ์ประมูล". English panel: `can_bid` also needs `may_bid?`, and the same notice precedes the invited branch. Admin page: hints and invite list speak of "ผู้ใช้ที่มีสิทธิ์ประมูล"; rows show the status without a grade.
- [ ] **Step 7: Demo seed.** User 26 joins the English demo through `invite!(...).accept!`; update the grade comments.
- [ ] **Step 8: Run** the full suite — PASS. `bin/rails bidding:demo_seed` prints its JSON line.
- [ ] **Step 9: Commit** `feat: let the bidding right decide who may join and bid`.

### Task 3: foreign keys from bidding tables to users

**Files:**
- Create: `db/migrate/20261129130000_add_user_foreign_keys_to_bidding_tables.rb`
- Modify: `db/schema.rb` (generated), header comments of `app/models/{auction,auction_participant,bid,audit_log}.rb` where they say a user id has no key
- Test: `test/models/{database_schema,mock_data_boundary}_test.rb`

**Interfaces:**
- Produces: keys to `users` from `auctions.created_by_id`, `auction_participants.user_id`, `.invited_by_id`, `.revoked_by_id`, `bids.user_id`, `audit_logs.actor_id`; no `on_delete`, no new indexes.

- [ ] **Step 1: Write the failing tests.** `database_schema_test.rb`: "bidding tables point at users" asserts the six columns above appear in `connection.foreign_keys` with `to_table` `"users"`; "a user with bidding history can't be deleted" creates an auction and a bid by user 21, then `assert_raises(ActiveRecord::InvalidForeignKey)` around `User.find(21).destroy` and around `User.find(1).destroy`, each inside `transaction(requires_new: true)`. In `mock_data_boundary_test.rb`, `MockDataMissingUserPagesTest` deletes only the item sellers 11 and 12 (a participant can no longer lose its user) and drops the "ผู้ใช้ #22" assertion.
- [ ] **Step 2: Run** `bin/rails test test/models/database_schema_test.rb` — expect FAIL.
- [ ] **Step 3: Migration** with six `add_foreign_key` calls; `bin/rails db:migrate`.
- [ ] **Step 4: Run** the full suite — PASS.
- [ ] **Step 5: Commit** `feat: link bidding records to users in the database`.

### Task 4: onboarding pages gate nothing

**Files:**
- Modify: `app/controllers/onboarding/{base,confirmations}_controller.rb`, `app/views/onboarding/{_access,_intro}.html.erb`, `app/views/onboarding/confirmations/show.html.erb`, `app/views/onboarding/employments/edit.html.erb`, `app/views/onboarding/identities/edit.html.erb`, the route comment in `config/routes.rb`
- Test: `test/integration/onboarding/*_test.rb`

**Interfaces:**
- Consumes: `require_login`, `MockData.available?`.

- [ ] **Step 1: Write the failing tests.** Replace each "… get 404" test with: guest → redirect to `new_accounts_session_path`; admin → 404; seller 11 → let in (success on step 1; later steps redirect to the missing step, as for anyone). Add to `identity_test.rb` "the live site answers 404": with `Rails.env = "production"` (restored in `ensure`, as `product_onboarding/page_test.rb` does), a logged-in user gets 404 on GET and PATCH and the store holds nothing new. In `confirmation_test.rb` the three grade-specific assertions become one: `.ob-access` matches /ยังไม่มีผลต่อสิทธิ์ประมูล/ for grades A, D and E.
- [ ] **Step 2: Run** `bin/rails test test/integration/onboarding` — expect FAIL.
- [ ] **Step 3: Base controller**, in this order: 404 unless `MockData.available?`; `require_login`; 404 for an admin.
- [ ] **Step 4: Text.** `_access` takes no locals and says "คะแนนและเกรดนี้ยังไม่มีผลต่อสิทธิ์ประมูล สิทธิ์ประมูลให้โดยแอดมิน"; the success page always links to the overview. Intro: heading "ยืนยันตัวตน", text "ขั้นตอนนี้ยังไม่มีผลต่อสิทธิ์ประมูล". Employment note drops "และระหว่างนั้นจะยังเข้าร่วมประมูลไม่ได้". Consent purpose ends at "เพื่อยืนยันตัวตน". Remove `@tries_left` from the confirmations controller.
- [ ] **Step 5: Run** the full suite — PASS.
- [ ] **Step 6: Commit** `feat: open the old onboarding pages to signed-in users and gate nothing`.

### Task 5: documents, leftovers and final check

**Files:**
- Modify: `ai/context/changelog.md`, `ai/knowledge/{accounts,mock-data,module-map,bidding-bids}.md`, `docs/decision/{bidding,user-onboarding,product-direction,auth,deployment,repo-and-collaboration,README}.md`, `config/environments/production.rb`, `test/integration/accounts/session_test.rb`

- [ ] **Step 1: Changelog** (Thai, template at the top): the right decides; grades and proof of income retired; onboarding gates nothing and is closed on the live site; after pull `bin/rails db:migrate`, and if it fails on a foreign key, `bin/rails db:reset` (erases your development and test data); branches using `buyer?`, `seller?`, `grade_at_entry` or a made-up `user_id` in tests must change.
- [ ] **Step 2: `accounts.md`** console section: grant and remove each right with `update!`, each followed by `AuditLog.record!(action: "user.bidding_right_granted" / "…_removed" / "user.selling_right_…", entity: user)`; say that removing the right stops new bids only.
- [ ] **Step 3: Decisions and knowledge.** Record decisions 1–4 with What/Why/Trade-off/Alternative/Source; remove "the code still checks the grade" and its like; update the module map's `BuyerStanding` and `Current.user` rows and the mock-data list (rights done, items next). `repo-and-collaboration.md`: the lead's own pull requests may auto-merge (lead, 2026-11-29); GitGuardian and `branch_name` are not required checks, so look first; hold one that has a step before merging. `deployment.md`: first admin created; backups need Railway's Pro plan (seen 2026-11-29), still open.
- [ ] **Step 4: Leftovers.** Rename the test "logging in forgets what the browser session held before" to say it checks logout; correct the `/up` comment in `production.rb`; add to `auth.md` that sign-up reveals whether an email has an account, kept for a usable message and limited per IP.
- [ ] **Step 5: Final check:** `bin/rails db:test:prepare test`, `bin/rubocop`, `bin/brakeman --no-pager` — all clean. `grep -rnE "grade_at_entry|income_proof|\b(buyer|seller)\?" app lib config test` prints nothing. In development, as `buyer-a@example.test`, register for the sealed demo and bid; remove the right in the console and see the page refuse.
- [ ] **Step 6: Commit** `docs: record the move to rights`.

## After merging (verify, then the lead)

- Deploy succeeds; `/up`, `/`, `/bidding/auctions` answer 200; `/user-onboarding` answers 404 logged in and out; the admin page loads.
- Still open for the lead: database backups, the three `ACTIVE_RECORD_ENCRYPTION_*` variables before real bidding. Granting rights on the live site has no use until PR 4 brings items.
