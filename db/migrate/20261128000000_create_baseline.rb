# Baseline for PostgreSQL: the five tables as the eight SQLite migrations left them
# (docs/specs/2026-11-28-foundation-design.md). Production held no data worth keeping, so those
# migrations were replaced and no rows are moved. auction_id and bids.lot_id are bigint here, and
# audit_logs.data is jsonb. Items and users are not tables yet, so their ids have no foreign key.
class CreateBaseline < ActiveRecord::Migration[8.1]
  def change
    create_table :auctions do |t|
      t.string :title, null: false
      t.text :description
      t.string :auction_type, null: false
      t.string :visibility, default: "public", null: false
      t.string :status, default: "draft", null: false
      t.datetime :starts_at, null: false
      t.datetime :ends_at, null: false
      t.bigint :created_by_id, null: false
      t.datetime :scheduled_at
      t.datetime :cancelled_at
      t.text :cancel_reason
      t.timestamps

      t.index %i[status starts_at]
      t.check_constraint "auction_type <> 'english' OR visibility = 'invite_only'", name: "auctions_english_invite_only"
      t.check_constraint "auction_type IN ('sealed_first_price', 'english')", name: "auctions_type_valid"
      t.check_constraint "ends_at > starts_at", name: "auctions_ends_after_starts"
      t.check_constraint "status <> 'cancelled' OR cancel_reason IS NOT NULL", name: "auctions_cancel_has_reason"
      t.check_constraint "status IN ('draft', 'scheduled', 'live', 'awaiting_approval', 'published', 'cancelled')",
                         name: "auctions_status_valid"
      t.check_constraint "visibility IN ('public', 'invite_only')", name: "auctions_visibility_valid"
    end

    # An item can sit in only one lot that is still open.
    create_table :auction_lots do |t|
      t.references :auction, null: false
      t.bigint :item_id, null: false
      t.integer :lot_no, null: false
      t.bigint :min_price_cents, null: false
      t.bigint :bid_increment_cents
      t.bigint :current_price_cents
      t.bigint :leader_bid_id
      t.string :status, default: "scheduled", null: false
      t.integer :bid_count, default: 0, null: false
      t.timestamps

      t.index %i[auction_id item_id], unique: true
      t.index %i[auction_id lot_no], unique: true
      t.index :item_id, unique: true, name: "one_open_lot_per_item", where: "status IN ('scheduled', 'live', 'closed')"
      t.index :leader_bid_id
      t.check_constraint "bid_increment_cents IS NULL OR bid_increment_cents > 0", name: "auction_lots_increment_positive"
      t.check_constraint "lot_no BETWEEN 1 AND 10", name: "auction_lots_max_ten"
      t.check_constraint "min_price_cents > 0", name: "auction_lots_min_price_positive"
      t.check_constraint "status IN ('scheduled', 'live', 'closed', 'sold', 'unsold', 'cancelled')",
                         name: "auction_lots_status_valid"
    end

    create_table :auction_participants do |t|
      t.references :auction, null: false
      t.bigint :user_id, null: false
      t.string :source, null: false
      t.string :status, null: false
      t.bigint :invited_by_id
      t.datetime :accepted_at
      t.datetime :revoked_at
      t.bigint :revoked_by_id
      t.string :grade_at_entry, null: false
      t.timestamps

      t.index %i[auction_id user_id], unique: true
      t.index %i[user_id status]
      t.check_constraint "(source = 'registered' AND status IN ('registered', 'revoked')) OR " \
                         "(source = 'invited' AND status IN ('invited', 'accepted', 'revoked'))",
                         name: "participants_status_matches_source"
      t.check_constraint "source <> 'invited' OR invited_by_id IS NOT NULL", name: "participants_invite_has_inviter"
      t.check_constraint "source IN ('registered', 'invited')", name: "participants_source_valid"
      t.check_constraint "status IN ('registered', 'invited', 'accepted', 'revoked')", name: "participants_status_valid"
    end

    # Append-only, enforced by the model. Taking UPDATE and DELETE on this table away from the
    # app's database role is still to do (ai/knowledge/bidding-bids.md). amount_cents is text
    # because it is stored encrypted.
    create_table :bids do |t|
      t.bigint :lot_id, null: false
      t.bigint :user_id, null: false
      t.string :auction_type, null: false
      t.text :amount_cents, null: false
      t.string :idempotency_key, null: false
      t.datetime :created_at, null: false

      t.index %i[lot_id created_at]
      t.index %i[lot_id user_id], unique: true, name: "one_sealed_bid_per_user",
                                  where: "auction_type = 'sealed_first_price'"
      t.index %i[user_id idempotency_key], unique: true
      t.check_constraint "auction_type IN ('sealed_first_price', 'english')", name: "bids_type_valid"
      t.check_constraint "length(idempotency_key) BETWEEN 1 AND 200", name: "bids_idempotency_key_length"
    end

    # Shared, append-only audit trail. data is plain: store ids, never secrets such as sealed bid
    # amounts or national ids.
    create_table :audit_logs do |t|
      t.bigint :actor_id
      t.string :action, null: false
      t.string :entity_type, null: false
      t.bigint :entity_id, null: false
      t.jsonb :data, default: {}, null: false
      t.datetime :created_at, null: false

      t.index %i[action created_at]
      t.index %i[entity_type entity_id]
    end

    add_foreign_key :auction_lots, :auctions
    add_foreign_key :auction_lots, :bids, column: :leader_bid_id
    add_foreign_key :auction_participants, :auctions
    add_foreign_key :bids, :auction_lots, column: :lot_id
  end
end
