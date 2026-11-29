# Accounts and Login (foundation PR 2) Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** A person can sign up, log in and log out with a real account, and no code reads a mock user.

**Architecture:** `users` and `sessions` tables with Rails 8 style cookie sessions, written by hand in the `accounts` module (the generator's password mailer is not wanted). `Current.user` comes from the session; `buyer?` and `seller?` answer from two timestamp rights until PR 3. The remaining mock records that point at user ids load only in development and test.

**Tech Stack:** Rails 8.1, PostgreSQL, `has_secure_password` (`bcrypt`), Hotwire, Action Cable.

**Spec:** [`docs/specs/2026-11-28-foundation-design.md`](../specs/2026-11-28-foundation-design.md), section "PR 2: accounts and login".

## Global Constraints

- `users`: email (unique), password digest, display name, `admin`, `bidding_right_at`, `selling_right_at`. No identity data.
- No password reset mailer, no email of any kind. An admin resets passwords.
- Accounts code uses the `accounts` name everywhere: URL `/accounts`, controllers `Accounts::*`, views `app/views/accounts/`, CSS `accounts-*`, services `app/services/accounts/` (`project-structure.md`).
- User-facing text of new pages is Thai and lives in `config/locales/accounts.th.yml`.
- Login and sign-up are rate limited. Rights are checked on the server.
- The first production admin is created by hand in the Railway console; nothing in git creates one. No password literal in git, tests included (public repo, GitGuardian).
- Files in English except `ai/context/{project,changelog,glossary}.md`. Comments follow `.claude/skills/code-comments`.
- Branch: `yannawatsomon-feat-accounts-and-login`. Never push to `main`.
- Run commands in WSL. Tests: `bin/rails db:test:prepare test` (several minutes against the remote server). Never point development or tests at the `railway` database.

## Decisions for the lead (confirm when approving this plan)

1. **Mock records about users exist only in development and test.** Real accounts get ids from 1, the same ids the mock data uses, so without this a new real user could inherit grade A, an approved income proof, a mock national ID or mock items. Cost: the live site has no items to put in an auction until PR 4. (Rejected: starting real ids at 1000; `db/schema.rb` does not keep a sequence start, so a rebuilt database would collide silently.)
2. **Both mock demos end.** The flags go, as the spec says. `/product-onboarding` becomes development and test only until PR 4.
3. A login lasts **14 days**. Changing a password ends every session of that user.
4. Limits: login **10 per 3 minutes per IP** and **10 per 15 minutes per email** (someone can lock a victim out for 15 minutes); sign-up **10 per hour per IP**.
5. Password at least **8** characters; display name at most **60**. Email addresses are not verified.
6. Production **forces HTTPS** (`assume_ssl`, `force_ssl`, `/up` excluded).
7. Sample accounts take their password from `SAMPLE_USER_PASSWORD` in `.env`; unset, the seed makes a random one and prints it.

## Before merging (the lead, in Railway)

- Sign-up is **public** as soon as this merges, so real email addresses and password digests reach the database. Turn on database backups first.
- Development and test share that server: anyone holding an `.env` URL can read the accounts. Do not hand it out.
- In the app service console, check no bidding rows point at mock ids: `bin/rails runner 'puts [Auction, AuctionParticipant, Bid, AuditLog].map(&:count).inspect'` should print `[0, 0, 0, 0]`.

## Review Focus

1. A real production account whose id equals a mock id must get no grade, proof, onboarding answers or items (Task 2).
2. A sign-up request carrying `admin` or a right must create a plain account (Task 3).
3. The same email in another case or with spaces, or a double submit, must give one account and a Thai "already used" message, not a 500 (Tasks 1 and 3).
4. A short, blank or over-72-byte (25 Thai characters) password must give a Thai message with nothing in English and no 500 (Task 3).
5. A `return_to` pointing at another site must not leave this site (Task 4).

---

### Task 1: users and sessions

**Files:**
- Create: `db/migrate/20261129000000_create_users_and_sessions.rb`, `app/models/user.rb`, `app/models/session.rb`, `db/sample_users.yml`, `app/services/accounts/sample_users.rb`, `test/fixtures/users.yml`
- Modify: `Gemfile` (enable `gem "bcrypt", "~> 3.1.7"`), `Gemfile.lock`, `db/schema.rb` (generated), `db/seeds.rb`, `.env.example` (`SAMPLE_USER_PASSWORD=` with a comment), `test/test_helper.rb`, `.github/workflows/ci.yml`
- Test: `test/models/user_test.rb`, `test/models/session_test.rb`, `test/services/accounts/sample_users_test.rb`, `test/models/database_schema_test.rb`

**Interfaces:**
- Produces: `User` with `admin?`, `buyer?` (`bidding_right_at.present?`), `seller?` (`selling_right_at.present?`), `display_name`, `authenticate_by(email:, password:)`; `Session::LIFETIME = 14.days`, scopes `Session.active`, `Session.expired` (by `created_at`); `Accounts::SampleUsers.seed!(password: nil)`; test constant `TEST_PASSWORD`; fixtures with ids 1, 2, 11, 12, 21–26.

- [ ] **Step 1: Write the failing tests.**

```ruby
# test/models/user_test.rb
test "email is trimmed, lowercased and unique" do
  u = User.create!(email: "  New@Example.TEST ", display_name: " ก ", password: TEST_PASSWORD)
  assert_equal [ "new@example.test", "ก" ], [ u.email, u.display_name ]
  assert_not User.new(email: "NEW@example.test", display_name: "ข", password: TEST_PASSWORD).valid?
end
test "rights answer buyer? and seller?"          # nil → both false; timestamps → true; one account may hold both
test "an admin holds no rights"                  # invalid in the model, and update_columns raises StatementInvalid
test "password is 8 characters to 72 bytes"      # 7 chars, "ก" * 25 and blank are invalid
test "changing the password ends every session"   # two sessions → 0; changing display_name keeps them
# session_test.rb
test "a session older than 14 days is expired"   # travel 14.days + 1.second: in .expired, not in .active
# sample_users_test.rb
test "creates the sample ids with their rights and is safe to repeat"
  # User.delete_all; seed!(password: TEST_PASSWORD) twice → ids [1,2,11,12,21,22,23,24,25,26];
  # 1,2 admin; 11,12 seller only; 21..26 buyer only; the next created user gets id > 26
test "does nothing in production"                # Rails.env = "production" → no users created
test "leaves an id taken by someone else alone"  # existing id 21 with another email is unchanged
```

In `database_schema_test.rb` assert: check constraints `users_admin_holds_no_rights`, `users_email_lowercase`; unique index on `users.email`; foreign key `sessions.user_id`.

- [ ] **Step 2: Run** `bin/rails test test/models/user_test.rb test/models/session_test.rb test/services/accounts` — expect FAIL (`uninitialized constant User`).
- [ ] **Step 3: Migration.** `users`: `email`, `password_digest`, `display_name` (string, not null), `admin` (boolean, not null, default false), `bidding_right_at`, `selling_right_at` (datetime), timestamps; unique index on `email`; check `email = lower(email)` as `users_email_lowercase`; check `NOT admin OR (bidding_right_at IS NULL AND selling_right_at IS NULL)` as `users_admin_holds_no_rights`. `sessions`: `user` reference (not null, foreign key), `ip_address`, `user_agent`, timestamps. Run `bin/rails db:migrate`.
- [ ] **Step 4: Models.** `User`: `has_secure_password`; `has_many :sessions, dependent: :delete_all`; `normalizes :email` (strip, downcase) and `:display_name` (strip); email presence, uniqueness, `URI::MailTo::EMAIL_REGEXP`, max 254; display name presence, max 60; password minimum 8, `allow_nil`; admin-holds-no-rights validation; `after_update` deletes sessions when the digest changed. `Session`: `belongs_to :user`, the constant and the two scopes.
- [ ] **Step 5: Sample users.** `db/sample_users.yml` rows: `key`, `id`, `email` (`<key>@example.test`, dashes for underscores), `display_name` (today's `db/mock/users.yml` names), `admin`, `bidding_right`, `selling_right`; keys `admin_a`, `admin_b`, `seller_a`, `seller_b`, `buyer_a` … `buyer_f`. `seed!` returns without effect unless `Rails.env.local?`; creates missing rows with explicit ids; skips with a warning when the id or email belongs to a different row; sets `password` on creation (random and printed once when none given) and updates it only when one is given; ends with `reset_pk_sequence!("users")`. `db/seeds.rb` calls `Accounts::SampleUsers.seed!(password: ENV["SAMPLE_USER_PASSWORD"].presence)`.
- [ ] **Step 6: Fixtures.** `TEST_PASSWORD = SecureRandom.base58(16)` in `test_helper.rb`, defined before fixtures load; `test/fixtures/users.yml` is ERB over `db/sample_users.yml` with a `BCrypt::Engine::MIN_COST` digest.
- [ ] **Step 7: CI.** In "Prepare the production databases" add `User` and `Session` to the table check and `abort "production seed created users" if User.exists?`.
- [ ] **Step 8: Run** the tests of Step 2 plus `test/models/database_schema_test.rb` — PASS. Run the full suite — PASS (mock login still in place).
- [ ] **Step 9: Commit** `feat: add users and sessions tables with sample accounts`.

### Task 2: read users from the database; keep mock records out of production

**Files:**
- Modify: `app/models/{auction,auction_lot,auction_participant,auction_items,bid,mock_data,onboarding_store,buyer_standing}.rb`, `app/models/bidding/order_store.rb`, `app/models/product_onboarding/{item,review,store}.rb`, `app/helpers/product_onboarding_helper.rb`, `app/services/bidding/broadcaster.rb`, `app/controllers/admin/bidding/invitations_controller.rb`, every test file that calls `MockData.user`
- Test: `test/models/mock_data_boundary_test.rb`

**Interfaces:**
- Consumes: `User`, the fixtures.
- Produces: `MockData.available?` (`Rails.env.local?`); test helper `user(id) = User.find(id)` in `ActiveSupport::TestCase`; `ProductOnboarding::Review.from_seed(**attributes)` (frozen, no reviewer check).

- [ ] **Step 1: Write the failing tests.**

```ruby
test "production has no mock records about users" do
  with_production_env do   # sets Rails.env, resets the three stores before and after
    assert_empty MockData.items
    assert_empty ProductOnboarding::Store.all
    assert_empty OnboardingStore.all
    assert_empty BuyerStanding.approved_proof_ids
    real = User.find(21)
    assert_nil BuyerStanding.grade(real)
    assert_not BuyerStanding.onboarded?(real)
  end
end
test "mock records whose user is missing still load" do
  Session.delete_all; User.delete_all; ProductOnboarding::Store.reset!
  assert_equal 3, ProductOnboarding::Store.all.size
  assert_nil AuctionItems.seller(MockData.items.first)
end
test "admin pages cope with a missing user"  # lot item whose seller is gone, participant whose user is gone: 200, "ผู้ใช้ #<id>"
```

The last one is an integration test and logs in through the mock login until Task 3 changes the helper (the admin row it needs stays: delete only the seller and the buyer).

- [ ] **Step 2: Run** the new file — expect FAIL.
- [ ] **Step 3: Gate the four seeds** on `MockData.available?` (items, onboarding rows, income proofs, product items). Seed reviews go through `Review.from_seed`.
- [ ] **Step 4: Replace every user lookup** with `User.find_by(id:)`; `invitable_users` starts from `User.where(admin: false).where.not(bidding_right_at: nil).order(:id)`; `Item` and `Review` validations use `User.find_by(id:)&.seller?` / `&.admin?`. Remove `MockData.users` / `.user` only in Task 3 (the mock login still uses them).
- [ ] **Step 5: Tests.** Replace `MockData.user(n)` with `user(n)`; turn class constants built from it into methods; `onboarding_store_test.rb` checks `User`.
- [ ] **Step 6: Run** the full suite — PASS. **Commit** `refactor: read users from the database and keep mock records out of production`.

### Task 3: sign up, log in, log out; remove the mock login

**Files:**
- Create: `app/controllers/concerns/accounts/authentication.rb`, `app/controllers/accounts/{base,sessions,registrations}_controller.rb`, `app/views/accounts/{sessions,registrations}/new.html.erb`, `app/views/accounts/_nav.html.erb`, `app/views/layouts/accounts.html.erb`, `app/assets/stylesheets/accounts.css`, `config/locales/accounts.th.yml`, `test/test_helpers/session_test_helper.rb`, `test/integration/accounts/{registration,session}_test.rb`
- Modify: `app/models/current.rb` (`attribute :session`; `delegate :user`), `app/controllers/application_controller.rb`, `app/channels/application_cable/connection.rb`, `config/routes.rb`, `app/views/layouts/{bidding,bidding_admin,onboarding,product_onboarding}.html.erb`, `app/views/catalog/_page.html.erb`, `app/views/bidding/auctions/show.html.erb`, `app/views/bidding/lots/show.html.erb`, `app/controllers/product_onboarding/base_controller.rb` (`head :not_found unless Rails.env.local?`), `app/assets/stylesheets/bidding.css` (drop the demo banner), `lib/tasks/bidding_demo.rake`, `app/models/mock_data.rb` (items only)
- Delete: `app/controllers/mock_sessions_controller.rb`, `app/views/mock_sessions/`, `config/initializers/mock_bidding_demo.rb`, `config/initializers/mock_product_onboarding.rb`, `db/mock/users.yml`, `test/integration/bidding_demo_mode_test.rb`, the flag test in `test/integration/product_onboarding/page_test.rb`
- Test also: `test/channels/application_cable/connection_test.rb`, `test/integration/bidding_cable_session_test.rb`, the `login` helper in every integration test

**Interfaces:**
- Produces: routes `namespace :accounts { resource :session, only: %i[new create destroy]; resource :registration, only: %i[new create] }`; `Accounts::Authentication` with private `current_user`, `require_login`, `start_new_session_for(user)`, `terminate_session`, and `before_action :resume_session` (pages stay public unless they call `require_login`); cookie `cookies.signed[:session_id]` (`httponly`, `same_site: :lax`, expires in `Session::LIFETIME`); test helpers `sign_in_as(user)`, `sign_out`, `login(id) = sign_in_as(User.find(id))`.

- [ ] **Step 1: Write the failing tests.**

```ruby
test "sign up creates an account and logs in" do
  assert_difference "User.count", 1 do
    post accounts_registration_path, params: { user: { email: "p@example.test", display_name: "ผู้ใช้ใหม่",
      password: TEST_PASSWORD, password_confirmation: TEST_PASSWORD, admin: "1",
      bidding_right_at: Time.current, selling_right_at: Time.current } }
  end
  u = User.find_by!(email: "p@example.test")
  assert_equal [ false, false, false ], [ u.admin?, u.buyer?, u.seller? ]
  assert_redirected_to root_path
  follow_redirect!
  assert_select ".accounts-nav", /ผู้ใช้ใหม่/
end
test "a taken email in another case says so in Thai"        # 422, no new row
test "bad passwords answer in Thai"                          # 7 chars, blank, "ก" * 25, mismatch: 422, body has no /translation missing|too short|too long/i
test "log in, then log out"                                  # sessions +1 then back; nav shows login links again; admin lands on admin_bidding_auctions_path
test "a wrong password and an unknown email look the same"   # 422, same alert, no session
test "array parameters are refused without an error page"     # email: ["a"] → 422 or 400
test "an expired session is logged out"                      # travel past LIFETIME → bidding_bids_path redirects to login
test "a logged-in user is sent away from login and sign-up"  # redirect root_path
# connection_test.rb
test "a signed session cookie identifies the user; none, forged or expired is anonymous"
```

Rewrite `bidding_cable_session_test.rb` to log in through `POST accounts_session_path` and read the cookie it sets.

- [ ] **Step 2: Run** `bin/rails test test/integration/accounts test/channels` — expect FAIL (route helpers missing).
- [ ] **Step 3: Authentication.** `resume_session` sets `Current.session = Session.active.find_by(id: cookies.signed[:session_id])`. `start_new_session_for` calls `reset_session`, deletes the user's expired sessions, creates one with user agent and IP, writes the cookie. `terminate_session` destroys it, deletes the cookie, calls `reset_session`. `require_login` keeps today's HTML redirect (now to `new_accounts_session_path`) and JSON 401, with the message from `I18n.t("accounts.login_required", locale: :th)`. The cable connection uses the same lookup and stays anonymous otherwise.
- [ ] **Step 4: Controllers and views.** `Accounts::BaseController`: layout `accounts`, `around_action` running the request in `I18n.with_locale(:th)`, redirect away when logged in (not on `destroy`). Sessions: `User.authenticate_by(email: params[:email].to_s, password: params[:password].to_s)`; failure re-renders `new` with 422 and keeps the email; success goes to `admin_bidding_auctions_path` for admins, else `root_path`. Registrations: `params.expect(user: %i[email display_name password password_confirmation])`; rescue `ActiveRecord::RecordNotUnique` into the "taken" error. Pages reuse `.card`, `.field`, `.btn`, with `autocomplete` set on every field.
- [ ] **Step 5: Locale.** Attribute names and messages for `blank`, `taken`, `invalid`, `too_short`, `too_long`, `password_too_long`, `confirmation`, `errors.format`, and all page text.
- [ ] **Step 6: Navigation.** `accounts/_nav` (renders in Thai whatever the request locale): name and a logout button, or login and sign-up links. Use it in the catalog page header and the four module layouts in place of the mock links; add `shared/flash` to the catalog page. No `<aside>` in the partial (`home_controller_test` counts them).
- [ ] **Step 7: Remove the mock login** (the Delete list), `MockData.users` / `.user` / `User`, and every `mock_*` helper. `bidding:demo_seed` runs in development only, reads sample users with `User.find`, and aborts asking for `bin/rails db:seed` when they are missing.
- [ ] **Step 8: Move the tests** to the shared helper; `delete(mock_session_path)` becomes `sign_out`; redirects expect `new_accounts_session_path`.
- [ ] **Step 9: Run** the full suite — PASS. `git grep -nE "MockSession|mock_session|mock_login|MOCK_BIDDING|MOCK_PRODUCT|MockData\.users?\b|mock/users" -- app config lib test db` prints nothing.
- [ ] **Step 10: Commit** `feat: add sign-up, login and logout and remove the mock login`.

### Task 4: limits, return to the page, secure production

**Files:**
- Modify: `app/controllers/accounts/{base,sessions,registrations}_controller.rb`, `app/controllers/concerns/accounts/authentication.rb`, the guest login links in `app/views/bidding/{auctions,lots}/show.html.erb`, `config/environments/production.rb`, `config/locales/accounts.th.yml`
- Test: `test/integration/accounts/{rate_limit,return_to}_test.rb`, `test/integration/accounts/session_test.rb`

**Interfaces:**
- Produces: `Accounts::BaseController::RATE_LIMIT_STORE` (`ActiveSupport::Cache::MemoryStore`, one Puma process; tests clear it in `setup`); `session[:return_to]`; `new_accounts_session_path(return_to: path)`.

- [ ] **Step 1: Write the failing tests.**

```ruby
test "the 11th login from one IP is refused, even with the right password"   # redirect, Thai alert, no session
test "one email is limited across IPs"                                       # 11 tries with a different REMOTE_ADDR each; other emails still work
test "the 11th sign-up from one IP creates nothing"
test "login returns to the page the guest wanted"    # get bidding_bids_path → login → redirected back to it
test "a guest who pressed register returns to the auction"  # POST registration with a Referer → back to the auction page
test "return_to never leaves the site" do
  [ "https://evil.test/x", "//evil.test/x", "javascript:alert(1)" ].each do |bad|
    get new_accounts_session_path(return_to: bad)
    post accounts_session_path, params: { email: user(23).email, password: TEST_PASSWORD }
    assert_redirected_to root_path
    sign_out
  end
end
test "logout disconnects the user's cable connections"  # assert_broadcasts("action_cable/#{user.to_gid_param}", 1) { delete accounts_session_path }
```

- [ ] **Step 2: Run** them — expect FAIL.
- [ ] **Step 3: Limits**, all `only: :create, store: RATE_LIMIT_STORE`, redirecting to the form with a Thai alert. Sessions: `to: 10, within: 3.minutes, name: "ip"` and `to: 10, within: 15.minutes, name: "email"` (keyed on the stripped, downcased email). Registrations: `to: 10, within: 1.hour`.
- [ ] **Step 4: Return path.** `require_login` stores `request.fullpath` for GET, else `url_from(request.referer)`; `sessions#new` stores `url_from(params[:return_to])` when given; `create` reads it before `reset_session`.
- [ ] **Step 5: Logout** calls `ActionCable.server.remote_connections.where(current_user: user).disconnect`.
- [ ] **Step 6: Production:** `config.assume_ssl = true`, `config.force_ssl = true`, `config.ssl_options = { redirect: { exclude: ->(r) { r.path == "/up" } } }`.
- [ ] **Step 7: Run** the full suite — PASS. **Commit** `feat: rate limit accounts pages and force HTTPS in production`.

### Task 5: documents and final check

**Files:**
- Create: `ai/knowledge/accounts.md`
- Modify: `ai/context/changelog.md`, `ai/context/project.md` (the stale line saying live data is lost on every deploy), `ai/knowledge/{README,mock-data,module-map,bidding-conventions,product-onboarding-integration-points}.md`, `docs/decision/{README,auth,bidding,deployment,product-onboarding}.md`, `README.md`
- Delete: `ai/knowledge/bidding-demo-on-railway.md`

- [ ] **Step 1: `accounts.md`:** local sample accounts and `bin/rails db:seed`; in the production console, create the first admin with `require "io/console"` and `User.create!(email:, display_name:, password: IO.console.getpass("password: "), admin: true)`; grant a right with `update!(bidding_right_at: Time.current)`; reset a password (ends sessions). Placeholders only.
- [ ] **Step 2: Decisions** (`record-decision` skill): the seven choices above, as confirmed by the lead, in `auth.md` and `deployment.md`; mark the two demo-flag bullets Superseded in `bidding.md`, `product-onboarding.md` and `deployment.md`; fix the stale second-Railway-project bullet in `deployment.md`.
- [ ] **Step 3: Knowledge pages** describe what now exists; the module map's mock login row becomes the accounts row.
- [ ] **Step 4: Changelog** entry at the top (Thai). "หลัง pull ต้องทำ": `bundle install`, optionally set `SAMPLE_USER_PASSWORD`, `bin/rails db:prepare`, `bin/rails db:seed`, log in at `/accounts/session/new`.
- [ ] **Step 5: Verify:** `bin/rails db:test:prepare test`, `bin/rubocop`, `bin/brakeman --no-pager`, `bin/bundler-audit` all pass; in the browser on the local server, sign up, log out, log in, and open a bidding page as a seeded buyer.
- [ ] **Step 6: Commit** `docs: describe real accounts and login`.

## After merging (verify, then the lead)

- `/up` and `/` answer 200; `/accounts/session/new` loads over HTTPS with a `Strict-Transport-Security` header.
- The lead creates the first admin in the Railway console and signs in.
- After signing in, `Session.last.ip_address` in the console is the visitor's own address, also when the request sends a made-up `X-Real-IP` header. (Changed by the branch review: the log line shows Railway's proxy, so the app reads `X-Real-IP`.) If either check fails, the per-IP limits are shared or can be avoided: raise it before announcing the site.
