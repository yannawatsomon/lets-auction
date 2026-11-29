# Winners' orders and the bidders an admin took out of a lot (docs/plans/2026-11-29-orders-table.md),
# which lived in memory and were lost on every restart. Two new tables; nothing existing changes.
# The unique indexes keep one order per bidder and one open or paid order per lot.
class CreateOrders < ActiveRecord::Migration[8.1]
  def change
    create_table :orders do |t|
      t.references :lot, null: false, foreign_key: { to_table: :auction_lots }, index: false
      t.references :buyer, null: false, foreign_key: { to_table: :users }
      t.references :seller, null: false, foreign_key: { to_table: :users }
      t.bigint :amount_cents, null: false
      t.integer :rank, null: false
      t.datetime :offered_at, null: false
      t.datetime :payment_due_at, null: false
      t.string :status, null: false, default: "awaiting_payment"
      t.datetime :closed_at
      t.timestamps
      t.index %i[lot_id buyer_id], unique: true, name: "one_order_per_bidder_and_lot"
      t.index :lot_id, unique: true, where: "status IN ('awaiting_payment', 'paid')", name: "one_open_or_paid_order_per_lot"
      t.index %i[status payment_due_at]
      t.check_constraint "amount_cents > 0", name: "orders_amount_positive"
      t.check_constraint "rank > 0", name: "orders_rank_positive"
      t.check_constraint "status IN ('awaiting_payment', 'paid', 'expired', 'declined')", name: "orders_status_valid"
      t.check_constraint "(status = 'awaiting_payment') = (closed_at IS NULL)", name: "orders_closed_when_not_waiting"
    end

    create_table :lot_disqualifications do |t|
      t.references :lot, null: false, foreign_key: { to_table: :auction_lots }, index: false
      t.references :user, null: false, foreign_key: true
      t.string :reason, null: false
      t.timestamps
      t.index %i[lot_id user_id], unique: true
    end
  end
end
