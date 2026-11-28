# PostgreSQL Implementation Plan (foundation PR 1)

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** The app runs on PostgreSQL in development, test, CI and production, with the same behaviour as today.

**Architecture:** Development and test use databases of their own on the production PostgreSQL server (changed 2026-11-29), through URLs in a git-ignored `.env`. A guard stops the app when those URLs could erase the wrong database. The eight old migrations become one baseline for the five tables.

**Tech Stack:** Ruby 4.0.10, Rails 8.1, `pg`, `dotenv`, Solid Cache/Queue/Cable, GitHub Actions, Railway.

**Spec:** [`docs/specs/2026-11-28-foundation-design.md`](../specs/2026-11-28-foundation-design.md)

## Global Constraints

- Ruby from `.ruby-version` (4.0.10). Run every command in WSL from the repository root.
- Branch `yannawatsomon-refactor-switch-to-postgresql`, cut from `main` after the documentation PR is merged.
- This repo is public: no password, key or database URL in git, logs or chat. Never print `.env`.
- Never point development or tests at the live database (`railway`). Their database names carry
  `_dev` and `_test`.
- Merging to `main` deploys. Railway changes, push, opening the PR and merging happen only when
  the lead asks. Commit steps below wait for the lead's permission to commit.
- Code comments follow `.claude/skills/code-comments/SKILL.md`. Comments and docs are in English,
  except `ai/context/project.md` and `ai/context/changelog.md` (Thai).
- Production reads `APP_DATABASE_URL`, not `DATABASE_URL`: Rails applies `DATABASE_URL` to the
  primary database by itself, so setting it before this code ships would stop today's app.

## Review Focus

1. `DATABASE_URL` left in a developer's shell: a test run must refuse, not erase that database (Task 2).
2. Development and test URLs pointing at one database, or at the live one: refuse (Task 2).
3. Rows with equal sort keys: PostgreSQL returns them in any order, so paged lists must not repeat
   or skip rows (Task 3).
4. A many-core laptop against the remote server: parallel test workers can use up its connections
   (Task 2 sets `PARALLEL_WORKERS`).
5. Production started without `APP_DATABASE_URL`: the boot must fail so the health check keeps the
   previous deployment (Task 6).

---

### Task 1: Toolchain and baseline

**Files:** none changed.

**Interfaces:** Produces the baseline test counts that later tasks compare against.

- [ ] **Step 1:** Run `git -C ~/.rbenv/plugins/ruby-build pull && rbenv install 4.0.10`. Expect `ruby -v` in the repository to print `4.0.10`.
- [ ] **Step 2:** Run `bundle install`. Expect success.
- [ ] **Step 3:** Run `bin/rails db:test:prepare test`, `bin/rubocop` and `bin/brakeman --no-pager` on the untouched SQLite code. Record the run and assertion counts. All must pass before anything changes.

### Task 2: Development database, `.env` and guard

**Files:**
- Create: `config/database_guard.rb`, `test/config/database_guard_test.rb`, `.env.example`
- Modify: `Gemfile` (development and test group), `.gitignore` (add `!/.env.example`)

**Interfaces:**
- Produces: `DatabaseGuard.check!(env_name: String, env: #[]) -> nil`, raises `DatabaseGuard::Unsafe`.
  Environment variables `DEV_DATABASE_URL`, `TEST_DATABASE_URL`, `PARALLEL_WORKERS`.

- [ ] **Step 1: The lead writes `.env`** from `.env.example`, using the `DATABASE_URL` of the `Postgres` service (it has no `DATABASE_PUBLIC_URL`), with the private host replaced by the public TCP proxy address and the database name changed to `lets_auction_dev_<handle>` and `lets_auction_test_<handle>`. The agent does not read the file.
- [ ] **Step 2: Write the failing test**

```ruby
require "test_helper"
require Rails.root.join("config/database_guard").to_s

class DatabaseGuardTest < ActiveSupport::TestCase
  DEV = "postgresql://u:p@db.example.invalid:5432/lets_auction_dev_a".freeze
  TST = "postgresql://u:p@db.example.invalid:5432/lets_auction_test_a".freeze
  BOTH = { "DEV_DATABASE_URL" => DEV, "TEST_DATABASE_URL" => TST }.freeze

  def refused(env_name, env) = assert_raises(DatabaseGuard::Unsafe) { DatabaseGuard.check!(env_name:, env:) }
  def allowed(env_name, env) = assert_nil(DatabaseGuard.check!(env_name:, env:))

  test "DATABASE_URL is refused in development and test" do
    %w[development test].each { |name| refused(name, BOTH.merge("DATABASE_URL" => DEV)) }
  end

  test "test needs its own URL" do
    refused("test", { "DEV_DATABASE_URL" => DEV })
  end

  test "development needs its own URL" do
    refused("development", { "TEST_DATABASE_URL" => TST })
  end

  test "CI runs with only the test URL" do
    allowed("test", { "TEST_DATABASE_URL" => TST })
  end

  test "one database for both is refused, whatever the credentials" do
    same = DEV.sub("u:p@", "other:secret@") + "?sslmode=require"
    refused("test", { "DEV_DATABASE_URL" => DEV, "TEST_DATABASE_URL" => same })
  end

  test "the error never contains a URL" do
    error = refused("test", BOTH.merge("DATABASE_URL" => DEV))
    assert_no_match(/postgresql:|u:p/, error.message)
  end

  test "production is not checked" do
    allowed("production", {})
  end
end
```

- [ ] **Step 3:** Run `bin/rails test test/config/database_guard_test.rb`. Expect failure: cannot load `config/database_guard`.
- [ ] **Step 4:** Implement `DatabaseGuard` in `config/database_guard.rb` (plain Ruby, outside autoload). "Same database" means equal host, port and path. Do not activate it yet.
The guard also refuses a development name without `_dev` and a test name without `_test`
(changed 2026-11-29); `test/config/database_guard_test.rb` is the reference.

- [ ] **Step 5:** Add `gem "dotenv", require: "dotenv/load"` to the development and test group (already in `Gemfile.lock` through `kamal`). `.env.example` holds `DEV_DATABASE_URL`, `TEST_DATABASE_URL` (placeholders on `.invalid`, names ending in `_<your-handle>`) and `PARALLEL_WORKERS=2`.
- [ ] **Step 6:** Run `bundle install`, the guard test (expect 7 passes) and `git check-ignore -q .env && ! git check-ignore -q .env.example`.
- [ ] **Step 7: Commit** `Add database guard and local env file for PostgreSQL`

### Task 3: Switch to PostgreSQL

**Files:**
- Modify: `Gemfile`, `Gemfile.lock`, `config/database.yml`, `db/schema.rb` (regenerated), `test/models/auction_participant_test.rb`, `app/controllers/bidding/auctions_controller.rb`, `app/controllers/bidding/bids_controller.rb`, `app/controllers/bidding/invitations_controller.rb`, `app/controllers/admin/bidding/auctions_controller.rb`
- Create: `config/initializers/database_guard.rb`, `db/migrate/20261128000000_create_baseline.rb`, `test/models/database_schema_test.rb`, `test/integration/bidding_list_order_test.rb`
- Delete: the eight `db/migrate/20261111*.rb` files

**Interfaces:**
- Consumes: `DatabaseGuard.check!`.
- Produces: the schema every later foundation PR migrates from.

- [ ] **Step 1: Write the failing schema test**

```ruby
require "test_helper"

class DatabaseSchemaTest < ActiveSupport::TestCase
  CHECKS = {
    "auctions" => %w[auctions_cancel_has_reason auctions_ends_after_starts auctions_english_invite_only
                     auctions_status_valid auctions_type_valid auctions_visibility_valid],
    "auction_lots" => %w[auction_lots_increment_positive auction_lots_max_ten
                         auction_lots_min_price_positive auction_lots_status_valid],
    "auction_participants" => %w[participants_invite_has_inviter participants_source_valid
                                 participants_status_matches_source participants_status_valid],
    "bids" => %w[bids_idempotency_key_length bids_type_valid]
  }.freeze

  def db = ActiveRecord::Base.connection

  test "runs on PostgreSQL" do
    assert_equal "PostgreSQL", db.adapter_name
  end

  test "keeps every check constraint" do
    CHECKS.each { |table, names| assert_equal names, db.check_constraints(table).map(&:name).sort }
  end

  test "keeps the partial unique indexes bidding relies on" do
    [ [ "auction_lots", "one_open_lot_per_item" ], [ "bids", "one_sealed_bid_per_user" ] ].each do |table, name|
      index = db.indexes(table).find { |i| i.name == name }
      assert index&.unique && index.where.present?, name
    end
  end

  test "keeps the foreign keys and stores audit data as jsonb" do
    pairs = CHECKS.keys.flat_map { |t| db.foreign_keys(t).map { |k| [ k.from_table, k.column ] } }.sort
    assert_equal [ %w[auction_lots auction_id], %w[auction_lots leader_bid_id],
                   %w[auction_participants auction_id], %w[bids lot_id] ], pairs
    assert_equal "jsonb", db.columns("audit_logs").find { |c| c.name == "data" }.sql_type
  end
end
```

- [ ] **Step 2:** Run it. Expect "runs on PostgreSQL" to fail with `SQLite`.
- [ ] **Step 3:** In `Gemfile` replace `sqlite3` with `gem "pg", "~> 1.6"`, then `bundle install`.
- [ ] **Step 4:** Replace `config/database.yml` with:

```yaml
# PostgreSQL (docs/decision/stack.md). Local URLs come from .env (see .env.example).
default: &default
  adapter: postgresql
  encoding: unicode
  max_connections: <%= ENV.fetch("RAILS_MAX_THREADS") { 5 } %>

development:
  <<: *default
  url: <%= ENV["DEV_DATABASE_URL"] %>

# Erased and rebuilt by the tests.
test:
  <<: *default
  url: <%= ENV["TEST_DATABASE_URL"] %>

# Railway sets APP_DATABASE_URL. Cache, queue and cable are databases beside it on the same server.
<% app = ENV["APP_DATABASE_URL"].to_s %>
<% beside = ->(name) { app.empty? ? "" : URI.parse(app).tap { |u| u.path = "/#{name}" }.to_s } %>
production:
  primary:
    <<: *default
    url: <%= app %>
  cache:
    <<: *default
    url: <%= beside.call("lets_auction_cache") %>
    migrations_paths: db/cache_migrate
  queue:
    <<: *default
    url: <%= beside.call("lets_auction_queue") %>
    migrations_paths: db/queue_migrate
  cable:
    <<: *default
    url: <%= beside.call("lets_auction_cable") %>
    migrations_paths: db/cable_migrate
```

- [ ] **Step 5:** Add `config/initializers/database_guard.rb`: require the module and call `DatabaseGuard.check!(env_name: Rails.env.to_s, env: ENV)`.
- [ ] **Step 6:** Write the baseline migration from the current `db/schema.rb`: same tables, columns, defaults, indexes, check constraints and foreign keys, with `auction_id` and `bids.lot_id` as `bigint` references and `audit_logs.data` as `jsonb`. Delete the old migrations, then run `bin/rails db:drop db:create db:migrate` (development database only) and `bin/rails db:test:prepare`.
- [ ] **Step 7:** Run the schema test. Expect 4 passes.
- [ ] **Step 8: Write the order test**: two scheduled sealed auctions with the same `starts_at`; after creating both, update the first (this moves its row physically); log in with `post(mock_session_path(user_id: 21))`; `get bidding_auctions_path` must show the first title before the second. Run it. It should fail; if PostgreSQL happens to return the right order, keep the test anyway.
- [ ] **Step 9:** Add `id` as the final sort key, in the same direction, to the five paged or limited lists: buyer auctions (`starts_at, id`), admin auctions (`starts_at desc, id desc`), my bids and my invitations (`created_at desc, id desc`), admin participants (`created_at, id`). Run the order test; expect a pass.
- [ ] **Step 10:** In `auction_participant_test.rb` "database keeps status consistent…", wrap the `update_columns` call in `AuctionParticipant.transaction(requires_new: true)`, because a failed statement otherwise aborts the whole PostgreSQL transaction.
- [ ] **Step 11:** Run `bin/rails test`. Expect the Task 1 count plus the 12 new tests, no failures. Fix remaining failures in the code or test that assumed SQLite, one cause per commit, without weakening an assertion about a bidding rule.
- [ ] **Step 12: Commit** `Switch the database to PostgreSQL with one baseline migration`

### Task 4: Real row locks

**Files:** Modify: `test/integration/bidding_concurrency_test.rb`, `app/services/bidding/place_english_bid.rb` (comment only)

- [ ] **Step 1: Add the test**

```ruby
test "a locked lot cannot be locked by a second connection" do
  lot = sealed_lot
  held = Queue.new
  release = Queue.new
  holder = Thread.new do
    ActiveRecord::Base.connection_pool.with_connection do
      AuctionLot.transaction do
        AuctionLot.find(lot.id).lock!
        held << true
        release.pop
      end
    end
  end
  held.pop
  assert_raises(ActiveRecord::LockWaitTimeout) do
    AuctionLot.transaction { AuctionLot.lock("FOR UPDATE NOWAIT").find(lot.id) }
  end
ensure
  release << true
  holder&.join
end
```

- [ ] **Step 2:** Run `bin/rails test test/integration/bidding_concurrency_test.rb test/services/bidding/place_english_bid_test.rb` three times. Expect passes each time. If a threaded test inside a transactional test is unstable, move it to the concurrency test file, which uses its own connections.
- [ ] **Step 3:** Replace the SQLite wording in both files' comments. Keep the compare-and-set on `bid_count`.
- [ ] **Step 4: Commit** `Test bid concurrency against PostgreSQL row locks`

### Task 5: CI, Docker and documents

**Files:**
- Modify: `.github/workflows/ci.yml`, `Dockerfile`, `README.md`, `.gitignore` and `.dockerignore` (comments), `ai/knowledge/mock-data.md`, `ai/knowledge/bidding-bids.md`, `ai/context/changelog.md`, `docs/decision/stack.md`, `docs/decision/README.md`, `docs/decision/deployment.md`
- Create: `ai/knowledge/database.md`

- [ ] **Step 1:** CI `test` job: add a `postgres` service using PostgreSQL 18 (the live server's major version), no password (`trust`, throwaway server), port 5432, health check `pg_isready`; set `TEST_DATABASE_URL: postgresql://postgres@localhost:5432/lets_auction_test` on the test step.
- [ ] **Step 2:** `Dockerfile`: in the base stage replace `sqlite3` with `postgresql-client`; add `libpq-dev` to the build stage.
- [ ] **Step 3:** `ai/knowledge/database.md`: the shared Railway server and its risks, `.env`, per-person database names, the guard's rules, `bin/rails db:prepare`, why tests are slow from a laptop and that CI runs the full suite, and that revoking `UPDATE`/`DELETE` on `bids` is still not done. Link it from `ai/knowledge/README.md`.
- [ ] **Step 4:** README "Run it" gains the `.env` step. Remove or correct the SQLite statements in the listed knowledge and decision files.
- [ ] **Step 5:** Changelog entry at the top (Thai). "หลัง pull ต้องทำ": Ruby 4.0.10, ask the lead for access to the development database, copy `.env.example` to `.env`, `bundle install`, `bin/rails db:prepare`.
- [ ] **Step 6:** Run `bin/rails test`, `bin/rubocop`, `bin/brakeman --no-pager`, `bin/bundler-audit`, and `git grep -niI sqlite -- app config lib test Gemfile Dockerfile .github README.md` (expect only `config/deploy.yml`).
- [ ] **Step 7:** With `APP_DATABASE_URL` unset, run `RAILS_ENV=production SECRET_KEY_BASE_DUMMY=1 bin/rails runner 'ActiveRecord::Base.connection.verify!'`. Expect a connection error and a non-zero exit.
- [ ] **Step 8: Commit** `Run CI and the container on PostgreSQL and document it`

### Task 6: Ship

**Files:** none changed. Every step needs the lead.

- [ ] **Step 1:** Railway. Done on 2026-11-28 and 29: PostgreSQL 18 and the app in Singapore, `APP_DATABASE_URL`, health check `/up`, `PORT=80`. Left: turn on backups before real data, and decide what the second Railway project that deploys `main` needs.
- [ ] **Step 2:** Confirm by name that `ACTIVE_RECORD_ENCRYPTION_PRIMARY_KEY`, `ACTIVE_RECORD_ENCRYPTION_DETERMINISTIC_KEY`, `ACTIVE_RECORD_ENCRYPTION_KEY_DERIVATION_SALT` and `RAILS_MASTER_KEY` exist. Do not read their values.
- [ ] **Step 3:** Push and open the PR. Expect all CI jobs green.
- [ ] **Step 4:** Merge. Watch the deployment: the log shows `db:prepare` succeeding and the health check passing. If it fails, the previous deployment stays; fix forward in a new PR.
- [ ] **Step 5:** `/up` returns 200, the home and `/bidding/auctions` pages load, and the four databases exist on the production server.
