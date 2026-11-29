# Ties every user id in the bidding tables to a real account, so a person with bidding history
# can't be deleted and no record can name a user who never existed. It fails on rows that point at
# a missing user (a development database filled before accounts existed): see
# ai/context/changelog.md. The live tables held no such rows when this was written.
class AddUserForeignKeysToBiddingTables < ActiveRecord::Migration[8.1]
  def change
    add_foreign_key :auctions, :users, column: :created_by_id
    add_foreign_key :auction_participants, :users
    add_foreign_key :auction_participants, :users, column: :invited_by_id
    add_foreign_key :auction_participants, :users, column: :revoked_by_id
    add_foreign_key :bids, :users
    add_foreign_key :audit_logs, :users, column: :actor_id
  end
end
