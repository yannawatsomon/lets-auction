# A lot names an item in the table. It fails on lots that point at ids no item has (a development
# database holding demo auctions built from the old mock items): see ai/context/changelog.md. The
# live site had no lots when this was written.
class AddItemForeignKeyToAuctionLots < ActiveRecord::Migration[8.1]
  def change
    add_foreign_key :auction_lots, :items
  end
end
