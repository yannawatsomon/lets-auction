# The credit grade no longer decides who may bid (docs/decision/product-direction.md), so the
# grade stored on each participant goes. The live table was empty when this was written.
class DropGradeFromAuctionParticipants < ActiveRecord::Migration[8.1]
  def change
    remove_column :auction_participants, :grade_at_entry, :string, null: false
  end
end
