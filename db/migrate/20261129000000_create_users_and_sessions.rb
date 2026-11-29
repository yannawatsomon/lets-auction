# Real accounts and logins (docs/specs/2026-11-28-foundation-design.md, PR 2). Two new tables;
# no existing data changes. The bidding tables get foreign keys to users in a later step.
class CreateUsersAndSessions < ActiveRecord::Migration[8.1]
  def change
    create_table :users do |t|
      t.string :email, null: false
      t.string :password_digest, null: false
      t.string :display_name, null: false
      t.boolean :admin, null: false, default: false
      # When the right was granted; nil means the account doesn't have it.
      t.datetime :bidding_right_at
      t.datetime :selling_right_at
      t.timestamps
      t.index :email, unique: true
      # The unique index is then case-insensitive for any writer, not only the model.
      t.check_constraint "email = lower(email)", name: "users_email_lowercase"
      # Admins are separate accounts (docs/decision/product-direction.md).
      t.check_constraint "NOT admin OR (bidding_right_at IS NULL AND selling_right_at IS NULL)",
        name: "users_admin_holds_no_rights"
    end

    create_table :sessions do |t|
      t.references :user, null: false, foreign_key: true
      t.string :ip_address
      t.string :user_agent
      t.timestamps
    end
  end
end
