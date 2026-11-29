# Creates the sample items in db/sample_items.yml for local use.
#
# Connects: db/seeds.rb calls it after Accounts::SampleUsers (the sellers must exist);
#   test/fixtures/items.yml reads the same list. The demo auctions are built from these.
# Rules: development and test only. Safe to repeat; it never changes an item that is already there.
module Selling
  module SampleItems
    LIST = Rails.root.join("db/sample_items.yml")

    module_function

    def seed!
      return unless Rails.env.local?

      YAML.load_file(LIST).each do |row|
        existing = Item.find_by(id: row["id"])
        if existing
          warn "Sample item #{row["id"]} skipped: the id belongs to another item" unless existing.title == row["title"]
          next
        end

        # Created as a seller would, then put into its sample status.
        Item.create!(row.except("status")).update_columns(status: row["status"])
      end
      # Explicit ids don't move the sequence; without this the next item would reuse one.
      Item.connection.reset_pk_sequence!(Item.table_name)
    end
  end
end
