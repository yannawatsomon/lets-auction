# An admin's decisions on items (docs/specs/2026-11-29-rights-and-item-review-design.md). Adds a
# version number to items, so a decision from a page opened before the item changed is refused
# (existing items start at 0), and a new table of decisions.
class CreateItemReviews < ActiveRecord::Migration[8.1]
  def change
    add_column :items, :lock_version, :integer, null: false, default: 0

    create_table :item_reviews do |t|
      t.references :item, null: false, foreign_key: true, index: false
      t.references :admin, null: false, foreign_key: { to_table: :users }
      t.string :decision, null: false
      t.text :note
      t.datetime :created_at, null: false
      t.index %i[item_id created_at]
      t.check_constraint "decision IN ('approved', 'rejected', 'info_requested')", name: "item_reviews_decision_valid"
      t.check_constraint "decision = 'approved' OR note IS NOT NULL", name: "item_reviews_note_unless_approved"
    end
  end
end
