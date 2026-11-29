# Requests for the bidding or selling right, decided by an admin
# (docs/specs/2026-11-29-rights-and-item-review-design.md). A new table; rights already granted are
# untouched. The column is "kind" because "right" is a reserved word in SQL. The checks keep a
# console edit from storing half a decision.
class CreateRightRequests < ActiveRecord::Migration[8.1]
  def change
    create_table :right_requests do |t|
      t.references :user, null: false, foreign_key: true
      t.string :kind, null: false
      t.text :note
      t.string :status, null: false, default: "pending"
      t.text :reason
      t.references :decided_by, foreign_key: { to_table: :users }
      t.datetime :decided_at
      t.timestamps
      t.index :status
      t.index %i[user_id kind], unique: true, where: "status = 'pending'", name: "one_pending_right_request"
      t.check_constraint "kind IN ('bidding', 'selling')", name: "right_requests_kind_valid"
      t.check_constraint "status IN ('pending', 'approved', 'rejected')", name: "right_requests_status_valid"
      t.check_constraint "(status = 'pending') = (decided_at IS NULL) AND (decided_at IS NULL) = (decided_by_id IS NULL)",
        name: "right_requests_decision_complete"
      t.check_constraint "status <> 'rejected' OR reason IS NOT NULL", name: "right_requests_rejection_has_reason"
    end
  end
end
