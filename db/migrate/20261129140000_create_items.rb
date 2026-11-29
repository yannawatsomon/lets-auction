# Items sellers list (foundation PR 4). Replaces the products held in memory and in mock files; no
# data is moved. The checks keep a console edit from storing what the model would refuse.
class CreateItems < ActiveRecord::Migration[8.1]
  def change
    create_table :items do |t|
      t.references :seller, null: false, foreign_key: { to_table: :users }
      t.string :title, null: false
      t.text :description, null: false
      t.string :category, null: false
      t.string :contact_channel
      t.bigint :min_price_cents, null: false
      t.string :status, null: false, default: "pending_review"
      t.timestamps
      t.index :status
      t.check_constraint "min_price_cents > 0", name: "items_min_price_positive"
      t.check_constraint "status IN ('pending_review', 'info_requested', 'approved', 'rejected', 'in_auction', 'sold', 'withdrawn')",
        name: "items_status_valid"
    end
  end
end
