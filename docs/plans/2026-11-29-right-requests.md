# Identity and Right Requests (pull request A) Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** A user passes a mock identity step, asks for the bidding or selling right, and an admin approves or rejects it in the web.

**Architecture:** Identity is three columns on `users`. Requests are rows in `right_requests`, and their rules live in `Accounts::RightRequests`. Admin pages share one layout and base controller. The old 4-step onboarding is removed.

**Tech Stack:** Rails 8.1, PostgreSQL, Hotwire, Minitest.

**Spec:** [`docs/specs/2026-11-29-rights-and-item-review-design.md`](../specs/2026-11-29-rights-and-item-review-design.md), section "Pull request A".

## Global Constraints

- Anti-goal: a rule that holds today stops holding (who may bid or list, own-item block, a seller sees only their own items). Rewrite a test's setup, never drop a rule that still applies.
- Anti-goal: pages that ask for sensitive data, or real personal data in this public repo. Tests and samples use made-up names and phones.
- Every new page needs a login; admin pages answer 404 to everyone but admins, as the auction pages do.
- Thai pages with text in `config/locales/accounts.th.yml`. Files in English except `ai/context/{project,changelog,glossary}.md`.
- Names: `accounts` for user pages and services, `Admin::Accounts::*` and `app/views/admin/accounts/` for admin pages. Inside `module Admin`, call the services as `::Accounts::...`.
- No new gems. No Railway setting changes. Comments follow `.claude/skills/code-comments` (read it before editing).
- Branch `yannawatsomon-feat-rights-requests` (exists, local). Never push to `main`.
- Run commands in WSL. Full suite: `bin/rails db:test:prepare test`. Never point development or tests at the `railway` database.

## Decisions for the lead (confirmed by approving this plan)

1. **Header links:** "สิทธิ์ของฉัน" for users and "หน้าแอดมิน" for admins.
2. **The admin sees** the applicant's full name, email, phone and note.
3. **Identity stays editable**; the first verification time is kept.
4. **Admin accounts** see a notice on the identity and rights pages, and their writes there answer 404. On an auction page an admin reads that admin accounts don't bid, instead of being told to contact an admin.
5. **The column is `right_requests.kind`**, because `right` is a reserved word in SQL.
6. **Sample data:** accounts that hold a right are verified; seeds leave one bidding request from seller A waiting.

## Before merging

Nothing. Both migrations only add (nullable columns, a new table), and no Railway setting changes.

## Review Focus

1. Two decisions on one request at once (two admins, a double click): one wins, the other reads a Thai message, the right is granted once (Task 2).
2. A double submit, or asking while one request waits: one pending row, a Thai message, never a 500 (Task 2).
3. A guest, a non-admin and an admin on every new URL; a forged `user_id`, `status`, `identity_verified_at` or `kind=admin` changes nothing it shouldn't (Tasks 1, 3, 4).
4. A null byte, an array or hash where text is expected, a very long name or note: 400, 422 or a Thai message, never a 500 (Tasks 1 and 3).
5. An account given a right in the console without identity keeps bidding and listing, and its rights page shows the right as held (Task 3).

---

### Task 1: mock identity

**Files:**
- Create: `db/migrate/20261129160000_add_identity_to_users.rb`, `app/controllers/accounts/member_base_controller.rb`, `app/controllers/accounts/{identities,rights}_controller.rb`, `app/views/accounts/identities/show.html.erb`, `app/views/accounts/rights/show.html.erb`
- Modify: `app/models/user.rb`, `config/routes.rb`, `config/locales/accounts.th.yml`, `app/views/layouts/accounts.html.erb` (account links when logged in), `app/views/accounts/_nav.html.erb`, `config/initializers/filter_parameter_logging.rb`, `db/sample_users.yml`, `app/services/accounts/sample_users.rb`, `test/fixtures/users.yml`, `db/schema.rb` (generated)
- Test: `test/models/user_identity_test.rb`, `test/integration/accounts/identity_test.rb`, `test/models/database_schema_test.rb`, `test/services/accounts/sample_users_test.rb`

**Interfaces:**
- Produces: `User#verify_identity(full_name:, phone:, now: Time.current)` → true/false with errors; `User#identity_verified?`; routes `accounts_identity_path` (GET, PATCH), `accounts_rights_path` (GET); `Accounts::MemberBaseController` (layout `accounts`, `:th` locale, `require_login`).

- [ ] **Step 1: Write the failing tests.**

```ruby
# test/models/user_identity_test.rb
test "saving a name and a Thai mobile verifies at once"       # phone "081-234-5678" stored "+66812345678"; identity_verified? true
test "a later edit keeps the first verification time"
test "a missing or long name, or a bad phone, saves nothing"  # "", "a" * 101, "021234567", nil: false, errors on the field, reload unchanged
test "a null byte is dropped, not stored"                     # full_name "สม\u0000ชาย" saved as "สมชาย"
test "the database refuses a verified account without a name and phone"  # update_columns(identity_verified_at:) raises ActiveRecord::CheckViolation

# test/integration/accounts/identity_test.rb
test "a guest is sent to log in"                               # show and update
test "a user verifies and lands on their rights page"          # redirect accounts_rights_path; notice; page says verified
test "the form warns that this is a class demo"               # "กรุณาใช้ชื่อและเบอร์สมมติ"
test "invalid input shows Thai errors with status 422"
test "an array where text is expected answers 400 or 422"
test "forged fields are ignored"                              # identity_verified_at, admin, bidding_right_at, id of another user
test "an admin sees a notice and cannot save"                 # update → 404
test "the header links to the rights page for users and to the admin pages for admins"
test "name and phone are filtered from logs"                  # Rails.application.config.filter_parameters via ActiveSupport::ParameterFilter
```

  In `database_schema_test.rb` add `users_identity_complete` to the users checks. In `sample_users_test.rb`: every sample account holding a right is verified.
- [ ] **Step 2: Run** `bin/rails test test/models/user_identity_test.rb test/integration/accounts/identity_test.rb` — expect FAIL (`undefined method 'verify_identity'`, missing routes).
- [ ] **Step 3: Migration** `users`: `full_name` string, `phone` string, `identity_verified_at` datetime; check `users_identity_complete` (`identity_verified_at IS NULL OR (full_name IS NOT NULL AND phone IS NOT NULL)`). `bin/rails db:migrate`.
- [ ] **Step 4: Implement** the model (`normalizes :full_name` strips and drops null bytes; limit 100; phone through `ThaiPhoneNumber`), routes (`resource :identity, only: %i[show update]`, `resource :rights, only: :show` inside `namespace :accounts`), controllers with `params.expect(identity: %i[full_name phone])`, pages (the form shows the phone as `0XXXXXXXXX`), nav links, filters `:full_name, :phone`, samples (names `ผู้ใช้ตัวอย่าง <display name>`, phones `+668000000NN` from the id). The rights page shows only the identity state for now.
- [ ] **Step 5: Run** the full suite — PASS.
- [ ] **Step 6: Commit** `feat: add the mock identity step`.

### Task 2: right requests and their rules

**Files:**
- Create: `db/migrate/20261129170000_create_right_requests.rb`, `app/models/right_request.rb`, `app/services/accounts/right_requests.rb`, `test/fixtures/right_requests.yml` (empty, so loading clears the table)
- Modify: `app/models/user.rb`, `app/services/accounts/sample_users.rb`, `.github/workflows/ci.yml`, `db/schema.rb`
- Test: `test/services/accounts/right_requests_test.rb`, `test/integration/accounts/right_requests_concurrency_test.rb`, `test/models/database_schema_test.rb`, `test/services/accounts/sample_users_test.rb`

**Interfaces:**
- Consumes: `User#identity_verified?`.
- Produces: `RightRequest` (`KINDS = %w[bidding selling]`, `belongs_to :user`, `belongs_to :decided_by` optional, scopes `pending`, `oldest_first`, predicates `pending?`/`approved?`/`rejected?`); `User#right_requests`; `User#holds_right?(kind)`;
  `Accounts::RightRequests.submit!(user:, kind:, note: nil)` → `RightRequest`;
  `.approve!(id, admin:)`; `.reject!(id, admin:, reason:)`; all raise `Accounts::RightRequests::Error` with a Thai message.

- [ ] **Step 1: Write the failing tests.**

```ruby
# test/services/accounts/right_requests_test.rb
test "a verified user asks for a right and it waits"
test "refused: unverified, admin, unknown kind, right already held, note over 1000"
test "one waiting request per user and right"                 # second submit raises Error; the other kind is allowed
test "approval grants the right, names the admin and writes both audit rows"
  # actions "user.bidding_right_granted" (entity user) and "right_request.approved" (entity request), actor_id admin.id
test "approving someone who already holds the right keeps the grant time"   # only "right_request.approved"
test "rejection needs a reason of at most 500 characters and grants nothing"
test "a null byte in a note or a reason is dropped, not a database error"
test "after a rejection the user may ask again"
test "a decided request can't be decided again"
test "only an admin decides"
test "approving an account that became admin is refused and changes nothing"

# test/integration/accounts/right_requests_concurrency_test.rb  (use_transactional_tests = false)
test "two approvals at once grant once"                       # one Error; exactly one "user.bidding_right_granted" row
test "an approval and a rejection at once: one wins"          # status, right and audit rows agree
test "two submits at once leave one waiting request"
```

  `database_schema_test.rb`: checks `right_requests_kind_valid`, `right_requests_status_valid`, `right_requests_decision_complete`, `right_requests_rejection_has_reason`; unique partial index `one_pending_right_request`; foreign keys `user_id` and `decided_by_id` → `users`. `sample_users_test.rb`: seeding twice leaves one waiting bidding request from seller A; production seeds none; delete requests before users in teardown.
- [ ] **Step 2: Run** `bin/rails test test/services/accounts` — expect FAIL (`uninitialized constant Accounts::RightRequests`).
- [ ] **Step 3: Migration:** `user` (references users, not null), `kind` string not null, `note` text, `status` string not null default `pending`, `reason` text, `decided_by` (references users), `decided_at`; index `status`; unique index `[user_id, kind]` where `status = 'pending'`; the four checks (decision complete: pending ⇔ both decision columns null).
- [ ] **Step 4: Implement.** `submit!` locks the user row and judges fresh; a `RecordNotUnique` becomes the "already waiting" Error. Decisions lock the request row, refuse unless pending, and `approve!` locks the user row **before** writing anything (so it can't deadlock with `submit!`). Seeds and the CI production step (`RightRequest` table exists, none seeded) follow.
- [ ] **Step 5: Run** the full suite — PASS.
- [ ] **Step 6: Commit** `feat: add right requests and their rules`.

### Task 3: the user's rights page

**Files:**
- Create: `app/controllers/accounts/right_requests_controller.rb`
- Modify: `app/controllers/accounts/rights_controller.rb`, `app/views/accounts/rights/show.html.erb`, `config/routes.rb`, `config/locales/{accounts,selling}.th.yml`, `app/views/selling/items/index.html.erb`, `app/models/auction_participant.rb`, `app/views/bidding/auctions/show.html.erb`, `app/assets/stylesheets/accounts.css`
- Test: `test/integration/accounts/right_requests_test.rb`, `test/integration/bidding_participation_test.rb`, `test/integration/selling/items_test.rb`

**Interfaces:**
- Consumes: `Accounts::RightRequests.submit!`.
- Produces: `POST /accounts/right_requests` (`accounts_right_requests_path`, params `kind`, `note`).

- [ ] **Step 1: Write the failing tests.**

```ruby
test "a guest is sent to log in"
test "an unverified user is pointed to the identity page and gets no request button"
test "each right shows as held, waiting, rejected with its reason, or open to ask"
test "a right held without identity still shows as held"
test "asking creates a waiting request for the logged-in user only"   # forged user_id and status ignored
test "kind=admin, an array or a long note changes nothing and shows a message"   # never 500
test "an admin sees a notice and cannot ask"                    # create → 404
test "a user without a right is led to the rights page from selling and from an auction"
test "an admin on an auction page reads that admin accounts don't bid"
```

  Update the expected `bidding_right_required` message to `บัญชีนี้ยังไม่มีสิทธิ์ประมูล ขอได้ที่หน้า “สิทธิ์ของฉัน”`.
- [ ] **Step 2: Run** the three test files — expect FAIL (no route; old messages).
- [ ] **Step 3: Implement.** Plain forms, one per right that is open; the bidding note label is `ข้อมูลประกอบ เช่น ทรัพย์สินที่มี (ไม่บังคับ)`. Errors redirect back with the service's message. The selling notice and the auction page link to `accounts_rights_path`; the code and status of the bidding error stay.
- [ ] **Step 4: Run** the full suite — PASS.
- [ ] **Step 5: Commit** `feat: let users ask for rights`.

### Task 4: the admin queue and shared admin layout

**Files:**
- Create: `app/controllers/admin/base_controller.rb`, `app/controllers/admin/accounts/right_requests_controller.rb`, `app/views/layouts/admin.html.erb`, `app/views/admin/accounts/right_requests/index.html.erb`
- Modify: `app/controllers/admin/bidding/base_controller.rb`, `config/routes.rb`, `config/locales/accounts.th.yml`, `app/assets/stylesheets/accounts.css`
- Delete: `app/views/layouts/bidding_admin.html.erb`
- Test: `test/integration/admin/accounts/right_requests_test.rb`

**Interfaces:**
- Consumes: `.approve!`, `.reject!`, `RightRequest.pending.oldest_first`.
- Produces: `Admin::BaseController` (layout `admin`, 404 unless admin; sets no locale, so the auction pages keep theirs); routes `admin_accounts_right_requests_path`, `approve_admin_accounts_right_request_path`, `reject_admin_accounts_right_request_path`. Pull request B adds its menu entry to `layouts/admin`.

- [ ] **Step 1: Write the failing tests.**

```ruby
test "everyone but an admin gets 404"                           # guest and user, on index, approve, reject; nothing changes
test "lists waiting requests oldest first with name, email, phone and note"
test "approving grants the right and the request leaves the list"
test "rejecting needs a reason, which the user then reads"
test "deciding a decided or missing request shows a message or 404"
test "the admin menu links auctions and right requests, with the number waiting"   # on both kinds of admin page
```

- [ ] **Step 2: Run** the file — expect FAIL (no route).
- [ ] **Step 3: Implement.** The layout carries the menu (`จัดการ Auction`, `คำขอสิทธิ์ (N)`, `aria-current` on the current one) and keeps the auction pages looking as today (their `bidding` body and page classes). Show 50 requests at a time.
- [ ] **Step 4: Run** the full suite — PASS.
- [ ] **Step 5: Commit** `feat: review right requests in the admin pages`.

### Task 5: remove the old onboarding

**Files:**
- Delete: `app/controllers/onboarding/`, `app/controllers/onboardings_controller.rb`, `app/helpers/onboardings_helper.rb`, `app/views/{onboarding,onboardings}/`, `app/views/layouts/onboarding.html.erb`, `app/models/{user_onboarding,onboarding_store,onboarding_scoring,credit_assessment,credit_score,thai_national_id}.rb`, `db/mock/user_onboardings.yml`, `app/assets/stylesheets/onboarding.css`, `test/integration/onboarding/`, `test/models/{user_onboarding*,onboarding_scoring,onboarding_store,credit_score,thai_national_id,mock_data_boundary}_test.rb`
- Modify: `config/routes.rb`; comments naming the removed code (`user.rb`, `bidding/order_store.rb`, `bidding/bids_controller.rb`, `bidding/close_auction.rb`, the filter initializer)
- Test: `test/integration/accounts/identity_test.rb`

- [ ] **Step 1: Write the failing test** `"the old onboarding address is gone"`: a logged-in user gets 404 on `/user-onboarding`.
- [ ] **Step 2: Run** it — expect FAIL (200).
- [ ] **Step 3: Delete** the files and routes. Keep `ThaiPhoneNumber` and the `:national_id` log filter.
- [ ] **Step 4: Verify** `grep -rnE "OnboardingStore|UserOnboarding|CreditScore|ThaiNationalId|onboarding_path" app config db lib test` prints nothing; `bin/rails zeitwerk:check` and the full suite — PASS.
- [ ] **Step 5: Commit** `refactor: remove the old onboarding pages`.

### Task 6: documents

**Files:**
- Modify: `ai/context/{changelog,project,glossary}.md`, `ai/knowledge/{accounts,module-map,mock-data}.md`, `docs/decision/{product-direction,user-onboarding,auth,README}.md`

- [ ] **Step 1: Write.** Changelog entry in Thai (what changed, new pages, what is removed, after pulling: `bin/rails db:migrate db:seed`). Direction page: no asset upload for now, and the open questions this answers. Supersede, never delete, the bullets named in the spec's "Decisions this changes". `accounts.md`: identity, requests, admin pages; console commands stay for removing a right.
- [ ] **Step 2: Verify** links in the edited files resolve and `grep -rn "user-onboarding\|OnboardingStore" ai/knowledge README.md` shows only history.
- [ ] **Step 3: Commit** `docs: record right requests in the web`.

## After merging

The deploy ran; `/up`, `/` and `/bidding/auctions` answer 200; `/accounts/rights` sends a guest to log in; `/user-onboarding` answers 404; the admin right request page loads.
