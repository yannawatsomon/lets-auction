# An approval and an edit arriving together, each on its own database connection (no shared test
# transaction). The row lock must make the edit judge the item as the approval left it.
require "test_helper"

class ItemConcurrencyTest < ActiveSupport::TestCase
  self.use_transactional_tests = false

  setup do
    @item = Item.create!(seller: user(11), title: "ชื่อเดิม", description: "สภาพดี", category: "นาฬิกา", min_price_cents: 100_000)
  end

  teardown { Item.where(id: @item&.id).delete_all }

  def wait_for_blocked_connection
    sql = "SELECT count(*) FROM pg_stat_activity WHERE datname = current_database() AND wait_event_type = 'Lock'"
    deadline = Time.current + 20.seconds
    # uncached: the query cache would keep answering with the first count.
    until ActiveRecord::Base.uncached { ActiveRecord::Base.connection.select_value(sql) }.positive?
      flunk "nothing waited for the item lock" if Time.current > deadline
      sleep 0.05
    end
  end

  test "an edit that waits for an approval is refused: an approved item never changes afterwards" do
    held = Queue.new
    release = Queue.new
    approver = Thread.new do
      ActiveRecord::Base.connection_pool.with_connection do
        Item.transaction do
          Item.find(@item.id).transition!(:approved)
          held << true
          release.pop
        end
      end
    end
    held.pop
    editor = Thread.new do
      ActiveRecord::Base.connection_pool.with_connection do
        Item.find(@item.id).revise!(title: "แก้ทีหลัง")
        "edited"
      rescue Item::NotEditable
        "refused"
      end
    end
    wait_for_blocked_connection
    release.push(true)

    assert_equal "refused", editor.value
    assert_equal [ "approved", "ชื่อเดิม" ], @item.reload.values_at(:status, :title)
  ensure
    release&.push(true)
    approver&.join
    editor&.join
  end
end
