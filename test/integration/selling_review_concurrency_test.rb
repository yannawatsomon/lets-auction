# A review decision arriving with the seller's change, or with another decision, each on its own
# database connection (no shared test transaction): the item's row lock decides the order, and a
# decision is never applied to an item the admin didn't see.
require "test_helper"

class SellingReviewConcurrencyTest < ActiveSupport::TestCase
  self.use_transactional_tests = false

  ROUNDS = 10

  setup { @made = [] }

  teardown do
    ItemReview.where(item_id: @made).delete_all
    AuditLog.where(entity_type: "Item", entity_id: @made).delete_all
    Item.where(id: @made).delete_all
  end

  def waiting_item
    Item.create!(seller: user(11), title: "ของรอตรวจ", description: "สภาพดี", category: "นาฬิกา", min_price_cents: 100_000)
      .tap { |made| @made << made.id }
  end

  def decide(id, version, admin_id = 1)
    Selling::ItemReviews.decide!(id, admin: User.find(admin_id), decision: "approved", lock_version: version)
    :approved
  rescue Selling::ItemReviews::Error
    :refused
  end

  def withdraw(id)
    Item.find(id).transition!(:withdrawn)
    :withdrawn
  rescue Item::InvalidTransition
    :refused
  end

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

  def wait_until_blocked_or_done(thread)
    sql = "SELECT count(*) FROM pg_stat_activity WHERE datname = current_database() AND wait_event_type = 'Lock'"
    deadline = Time.current + 20.seconds
    # uncached: the query cache would keep answering with the first count.
    while thread.alive? && !ActiveRecord::Base.uncached { ActiveRecord::Base.connection.select_value(sql) }.positive?
      flunk "the change neither waited nor finished" if Time.current > deadline
      sleep 0.05
    end
  end

  test "a decision waits for the seller's edit in progress and is then refused" do
    made = waiting_item
    seen = made.lock_version
    held = Queue.new
    release = Queue.new
    seller = on_own_connection do
      Item.transaction do
        Item.find(made.id).revise!(title: "แก้ระหว่างตรวจ")
        held << true
        release.pop
      end
    end
    held.pop
    admin = on_own_connection { decide(made.id, seen) }
    wait_until_blocked_or_done(admin)
    assert admin.alive?, "the decision should wait for the edit"
    release.push(true)

    assert_equal :refused, admin.value
    assert made.reload.pending_review?
    assert_equal 0, ItemReview.where(item_id: made.id).count
  ensure
    release&.push(true)
    seller&.join
    admin&.join
  end

  test "two decisions at once leave one review" do
    ROUNDS.times do |round|
      made = waiting_item
      results = race([ -> { decide(made.id, made.lock_version, 1) }, -> { decide(made.id, made.lock_version, 2) } ])
      assert_equal %i[approved refused], results.sort, "round #{round}"
      assert_equal 1, ItemReview.where(item_id: made.id).count, "round #{round}"
      assert_equal 1, AuditLog.where(action: "item.approved", entity_id: made.id).count, "round #{round}"
    end
  end

  test "a withdrawal and an approval at once: the item and its reviews agree" do
    ROUNDS.times do |round|
      made = waiting_item
      decided, withdrawn = race([ -> { decide(made.id, made.lock_version) }, -> { withdraw(made.id) } ])
      reviews = ItemReview.where(item_id: made.id).count
      # An approved item may still be withdrawn, so both can succeed in that order.
      assert_equal :withdrawn, withdrawn, "round #{round}"
      assert_equal "withdrawn", made.reload.status, "round #{round}"
      assert_equal (decided == :approved ? 1 : 0), reviews, "round #{round}"
    end
  end
end
