# The mock identity step (docs/specs/2026-11-29-rights-and-item-review-design.md): a name and a
# phone on the account. The columns are nullable, so existing accounts keep working unverified.
class AddIdentityToUsers < ActiveRecord::Migration[8.1]
  def change
    add_column :users, :full_name, :string
    add_column :users, :phone, :string
    add_column :users, :identity_verified_at, :datetime
    add_check_constraint :users, "identity_verified_at IS NULL OR full_name IS NOT NULL AND phone IS NOT NULL",
      name: "users_identity_complete"
  end
end
