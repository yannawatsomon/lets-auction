# A seller withdrawing an item while an admin schedules the auction that holds it, each on its own
# database connection (no shared test transaction). Whichever goes first, a scheduled auction
# never holds a withdrawn item: PostgreSQL row locks decide the order.
require "test_helper"

class SellingConcurrencyTest < ActiveSupport::TestCase
  self.use_transactional_tests = false

  setup { @made = [] }

  teardown do
    AuctionLot.delete_all
    AuditLog.delete_all
    Auction.delete_all
    Item.where(id: @made).delete_all
  end

  def approved_item
    Item.create!(seller: user(11), title: "ของที่อนุมัติแล้ว", description: "สภาพดี", category: "นาฬิกา", min_price_cents: 100_000)
      .tap { |made| made.update_columns(status: "approved") }
      .tap { |made| @made << made.id }
  end

  def draft_with(held)
    Auction.create!(title: "S", auction_type: "sealed_first_price", starts_at: 1.hour.from_now, ends_at: 1.day.from_now,
      created_by_id: 1).tap { |a| a.add_item!(held) }
  end

  def withdraw(id)
    Item.find(id).transition!(:withdrawn)
    :withdrawn
  rescue Item::InvalidTransition
    :refused
  end

  def schedule(id)
    Auction.find(id).schedule!
    :scheduled
  rescue Auction::Error
    :refused
  end

  # Runs each block on its own connection, all starting at once. Returns their results.
  def race(blocks)
    ready = Queue.new
    go = Queue.new
    threads = blocks.map do |block|
      Thread.new do
        ActiveRecord::Base.connection_pool.with_connection do
          ready << true
          go.pop
          block.call
        end
      end
    end
    blocks.size.times { ready.pop }
    blocks.size.times { go << true }
    threads.map(&:value)
  end

  def wait_for_blocked_connection
    sql = "SELECT count(*) FROM pg_stat_activity WHERE datname = current_database() AND wait_event_type = 'Lock'"
    deadline = Time.current + 20.seconds
    # uncached: the query cache would keep answering with the first count.
    until ActiveRecord::Base.uncached { ActiveRecord::Base.connection.select_value(sql) }.positive?
      flunk "nothing waited for the item lock" if Time.current > deadline
      sleep 0.05
    end
  end

  test "scheduling waits for a withdrawal that holds the item, then refuses" do
    held_item = approved_item
    a = draft_with(held_item)
    held = Queue.new
    release = Queue.new
    seller = Thread.new do
      ActiveRecord::Base.connection_pool.with_connection do
        Item.transaction do
          Item.find(held_item.id).transition!(:withdrawn)
          held << true
          release.pop
        end
      end
    end
    held.pop
    admin = Thread.new { ActiveRecord::Base.connection_pool.with_connection { schedule(a.id) } }
    wait_for_blocked_connection
    release.push(true)

    assert_equal :refused, admin.value
    assert a.reload.draft?
    assert_equal "withdrawn", held_item.reload.status
  ensure
    release&.push(true)
    seller&.join
    admin&.join
  end

  # Holds a schedule! of this auction uncommitted while the block's change runs on another
  # connection, then commits. Returns what the change answered.
  def while_scheduling(id)
    held = Queue.new
    release = Queue.new
    first = Thread.new do
      ActiveRecord::Base.connection_pool.with_connection do
        Auction.transaction do
          Auction.find(id).schedule!
          held << true
          release.pop
        end
      end
    end
    held.pop
    second = Thread.new do
      ActiveRecord::Base.connection_pool.with_connection do
        yield Auction.find(id) # still reads as a draft: the schedule isn't committed
      rescue Auction::Error
        :refused
      end
    end
    wait_until_blocked_or_done(second)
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
    while thread.alive? && !ActiveRecord::Base.uncached { ActiveRecord::Base.connection.select_value(sql) }.positive?
      flunk "the change neither waited nor finished" if Time.current > deadline
      sleep 0.05
    end
  end

  test "a lot can't be removed while the auction is being scheduled" do
    kept = approved_item
    a = draft_with(kept)

    answer = while_scheduling(a.id) do |auction|
      auction.remove_lot!(auction.lots.first)
      :removed
    end

    assert_equal :refused, answer
    assert_equal [ kept.id ], a.reload.item_ids, "an item left in_auction with no lot could never be released"
    assert_equal "in_auction", kept.reload.status
  end

  test "a lot can't be added while the auction is being scheduled" do
    first_item = approved_item
    late_item = approved_item
    a = draft_with(first_item)

    answer = while_scheduling(a.id) do |auction|
      auction.add_item!(Item.find(late_item.id))
      :added
    end

    assert_equal :refused, answer
    assert_equal [ first_item.id ], a.reload.item_ids
    assert_equal "approved", late_item.reload.status
  end

  test "withdraw against schedule: one wins, and a scheduled auction's items are all in_auction" do
    10.times do |round|
      contested = approved_item
      a = draft_with(contested)

      results = race([ -> { withdraw(contested.id) }, -> { schedule(a.id) } ])

      if a.reload.scheduled?
        assert_equal [ :refused, :scheduled ], results, "round #{round}"
        assert_equal "in_auction", contested.reload.status
      else
        assert_equal [ :withdrawn, :refused ], results, "round #{round}"
        assert_equal "withdrawn", contested.reload.status
      end
    end
  end
end
