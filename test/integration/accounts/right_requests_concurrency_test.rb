# Requests and decisions arriving at the same moment, each on its own database connection (no
# shared test transaction): PostgreSQL row locks and the unique index decide, and a right is
# granted once (docs/specs/2026-11-29-rights-and-item-review-design.md).
require "test_helper"

class Accounts::RightRequestsConcurrencyTest < ActiveSupport::TestCase
  self.use_transactional_tests = false

  ROUNDS = 10

  setup do
    @account = User.create!(email: "race@example.test", display_name: "แข่ง", password: TEST_PASSWORD)
    @account.verify_identity(full_name: "ผู้ขอ", phone: "0812345678")
  end

  teardown do
    clear
    User.where(id: @account.id).delete_all
  end

  # No request, no audit row and no right, as before the first round.
  def clear
    AuditLog.delete_all
    RightRequest.delete_all
    User.where(id: @account.id).update_all(bidding_right_at: nil)
  end

  def submit
    Accounts::RightRequests.submit!(user: User.find(@account.id), kind: "bidding")
    :asked
  rescue Accounts::RightRequests::Error
    :refused
  end

  def approve(id, admin_id)
    Accounts::RightRequests.approve!(id, admin: User.find(admin_id))
    :approved
  rescue Accounts::RightRequests::Error
    :refused
  end

  def reject(id, admin_id)
    Accounts::RightRequests.reject!(id, admin: User.find(admin_id), reason: "ไม่ผ่าน")
    :rejected
  rescue Accounts::RightRequests::Error
    :refused
  end

  def waiting_request
    assert_equal :asked, submit
    RightRequest.pending.sole
  end

  def grants = AuditLog.where(action: "user.bidding_right_granted").count

  def on_own_connection = Thread.new { ActiveRecord::Base.connection_pool.with_connection { yield } }

  # Runs each block on its own connection, all starting at once. Returns their results.
  def race(blocks)
    ready = Queue.new
    go = Queue.new
    threads = blocks.map do |block|
      on_own_connection do
        ready << true
        go.pop
        block.call
      end
    end
    blocks.size.times { ready.pop }
    blocks.size.times { go << true }
    threads.map(&:value)
  end

  # Holds an approval of this request uncommitted while the block runs on another connection,
  # then commits. The block must wait for it. Returns what the block answered.
  def while_approving(id)
    held = Queue.new
    release = Queue.new
    first = on_own_connection do
      RightRequest.transaction do
        approve(id, 1)
        held << true
        release.pop
      end
    end
    held.pop
    second = on_own_connection { yield }
    wait_until_blocked_or_done(second)
    assert second.alive?, "the second change should wait for the approval in progress"
    release.push(true)
    second.value
  ensure
    release&.push(true)
    first&.join
    second&.join
  end

  def wait_until_blocked_or_done(thread)
    sql = "SELECT count(*) FROM pg_stat_activity WHERE datname = current_database() AND wait_event_type = 'Lock'"
    deadline = Time.current + 20.seconds
    # uncached: the query cache would keep answering with the first count.
    while thread.alive? && !ActiveRecord::Base.uncached { ActiveRecord::Base.connection.select_value(sql) }.positive?
      flunk "the change neither waited nor finished" if Time.current > deadline
      sleep 0.05
    end
  end

  test "an approval waits for the one in progress, then is refused" do
    asked = waiting_request
    assert_equal :refused, while_approving(asked.id) { approve(asked.id, 2) }
    assert_equal 1, grants
    assert_equal 1, asked.reload.decided_by_id
  end

  test "a rejection waits for an approval in progress, then is refused" do
    asked = waiting_request
    assert_equal :refused, while_approving(asked.id) { reject(asked.id, 2) }
    assert_equal "approved", asked.reload.status
    assert User.find(@account.id).bidding_right?
  end

  test "a request made during an approval waits and finds the right held" do
    asked = waiting_request
    assert_equal :refused, while_approving(asked.id) { submit }
    assert_equal 0, RightRequest.pending.count
  end

  test "two approvals at once grant once" do
    ROUNDS.times do |round|
      clear
      asked = waiting_request
      results = race([ -> { approve(asked.id, 1) }, -> { approve(asked.id, 2) } ])
      assert_equal %i[approved refused], results.sort, "round #{round}"
      assert_equal 1, grants, "round #{round}"
    end
  end

  test "an approval and a rejection at once: one wins" do
    ROUNDS.times do |round|
      clear
      asked = waiting_request
      results = race([ -> { approve(asked.id, 1) }, -> { reject(asked.id, 2) } ])
      held = User.find(@account.id).bidding_right?
      if asked.reload.approved?
        assert_equal [ :approved, :refused ], results, "round #{round}"
        assert_equal [ true, 1 ], [ held, grants ], "round #{round}"
      else
        assert_equal [ :refused, :rejected ], results, "round #{round}"
        assert_equal [ false, 0 ], [ held, grants ], "round #{round}"
      end
      assert_equal 0, AuditLog.where(action: asked.approved? ? "right_request.rejected" : "right_request.approved").count
    end
  end

  test "two submits at once leave one waiting request" do
    ROUNDS.times do |round|
      clear
      assert_equal %i[asked refused], race([ -> { submit }, -> { submit } ]).sort, "round #{round}"
      assert_equal 1, RightRequest.pending.count, "round #{round}"
    end
  end
end
