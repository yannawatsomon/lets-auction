# This file is auto-generated from the current state of the database. Instead
# of editing this file, please use the migrations feature of Active Record to
# incrementally modify your database, and then regenerate this schema definition.
#
# This file is the source Rails uses to define your schema when running `bin/rails
# db:schema:load`. When creating a new database, `bin/rails db:schema:load` tends to
# be faster and is potentially less error prone than running all of your
# migrations from scratch. Old migrations may fail to apply correctly if those
# migrations use external dependencies or application code.
#
# It's strongly recommended that you check this file into your version control system.

ActiveRecord::Schema[8.1].define(version: 2026_11_29_190000) do
  # These are extensions that must be enabled in order to support this database
  enable_extension "pg_catalog.plpgsql"

  create_table "auction_lots", force: :cascade do |t|
    t.bigint "auction_id", null: false
    t.bigint "item_id", null: false
    t.integer "lot_no", null: false
    t.bigint "min_price_cents", null: false
    t.bigint "bid_increment_cents"
    t.bigint "current_price_cents"
    t.bigint "leader_bid_id"
    t.string "status", default: "scheduled", null: false
    t.integer "bid_count", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["auction_id", "item_id"], name: "index_auction_lots_on_auction_id_and_item_id", unique: true
    t.index ["auction_id", "lot_no"], name: "index_auction_lots_on_auction_id_and_lot_no", unique: true
    t.index ["auction_id"], name: "index_auction_lots_on_auction_id"
    t.index ["item_id"], name: "one_open_lot_per_item", unique: true, where: "((status)::text = ANY ((ARRAY['scheduled'::character varying, 'live'::character varying, 'closed'::character varying])::text[]))"
    t.index ["leader_bid_id"], name: "index_auction_lots_on_leader_bid_id"
    t.check_constraint "bid_increment_cents IS NULL OR bid_increment_cents > 0", name: "auction_lots_increment_positive"
    t.check_constraint "lot_no >= 1 AND lot_no <= 10", name: "auction_lots_max_ten"
    t.check_constraint "min_price_cents > 0", name: "auction_lots_min_price_positive"
    t.check_constraint "status::text = ANY (ARRAY['scheduled'::character varying, 'live'::character varying, 'closed'::character varying, 'sold'::character varying, 'unsold'::character varying, 'cancelled'::character varying]::text[])", name: "auction_lots_status_valid"
  end

  create_table "auction_participants", force: :cascade do |t|
    t.bigint "auction_id", null: false
    t.bigint "user_id", null: false
    t.string "source", null: false
    t.string "status", null: false
    t.bigint "invited_by_id"
    t.datetime "accepted_at"
    t.datetime "revoked_at"
    t.bigint "revoked_by_id"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["auction_id", "user_id"], name: "index_auction_participants_on_auction_id_and_user_id", unique: true
    t.index ["auction_id"], name: "index_auction_participants_on_auction_id"
    t.index ["user_id", "status"], name: "index_auction_participants_on_user_id_and_status"
    t.check_constraint "source::text <> 'invited'::text OR invited_by_id IS NOT NULL", name: "participants_invite_has_inviter"
    t.check_constraint "source::text = 'registered'::text AND (status::text = ANY (ARRAY['registered'::character varying, 'revoked'::character varying]::text[])) OR source::text = 'invited'::text AND (status::text = ANY (ARRAY['invited'::character varying, 'accepted'::character varying, 'revoked'::character varying]::text[]))", name: "participants_status_matches_source"
    t.check_constraint "source::text = ANY (ARRAY['registered'::character varying, 'invited'::character varying]::text[])", name: "participants_source_valid"
    t.check_constraint "status::text = ANY (ARRAY['registered'::character varying, 'invited'::character varying, 'accepted'::character varying, 'revoked'::character varying]::text[])", name: "participants_status_valid"
  end

  create_table "auctions", force: :cascade do |t|
    t.string "title", null: false
    t.text "description"
    t.string "auction_type", null: false
    t.string "visibility", default: "public", null: false
    t.string "status", default: "draft", null: false
    t.datetime "starts_at", null: false
    t.datetime "ends_at", null: false
    t.bigint "created_by_id", null: false
    t.datetime "scheduled_at"
    t.datetime "cancelled_at"
    t.text "cancel_reason"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["status", "starts_at"], name: "index_auctions_on_status_and_starts_at"
    t.check_constraint "auction_type::text <> 'english'::text OR visibility::text = 'invite_only'::text", name: "auctions_english_invite_only"
    t.check_constraint "auction_type::text = ANY (ARRAY['sealed_first_price'::character varying, 'english'::character varying]::text[])", name: "auctions_type_valid"
    t.check_constraint "ends_at > starts_at", name: "auctions_ends_after_starts"
    t.check_constraint "status::text <> 'cancelled'::text OR cancel_reason IS NOT NULL", name: "auctions_cancel_has_reason"
    t.check_constraint "status::text = ANY (ARRAY['draft'::character varying, 'scheduled'::character varying, 'live'::character varying, 'awaiting_approval'::character varying, 'published'::character varying, 'cancelled'::character varying]::text[])", name: "auctions_status_valid"
    t.check_constraint "visibility::text = ANY (ARRAY['public'::character varying, 'invite_only'::character varying]::text[])", name: "auctions_visibility_valid"
  end

  create_table "audit_logs", force: :cascade do |t|
    t.bigint "actor_id"
    t.string "action", null: false
    t.string "entity_type", null: false
    t.bigint "entity_id", null: false
    t.jsonb "data", default: {}, null: false
    t.datetime "created_at", null: false
    t.index ["action", "created_at"], name: "index_audit_logs_on_action_and_created_at"
    t.index ["entity_type", "entity_id"], name: "index_audit_logs_on_entity_type_and_entity_id"
  end

  create_table "bids", force: :cascade do |t|
    t.bigint "lot_id", null: false
    t.bigint "user_id", null: false
    t.string "auction_type", null: false
    t.text "amount_cents", null: false
    t.string "idempotency_key", null: false
    t.datetime "created_at", null: false
    t.index ["lot_id", "created_at"], name: "index_bids_on_lot_id_and_created_at"
    t.index ["lot_id", "user_id"], name: "one_sealed_bid_per_user", unique: true, where: "((auction_type)::text = 'sealed_first_price'::text)"
    t.index ["user_id", "idempotency_key"], name: "index_bids_on_user_id_and_idempotency_key", unique: true
    t.check_constraint "auction_type::text = ANY (ARRAY['sealed_first_price'::character varying, 'english'::character varying]::text[])", name: "bids_type_valid"
    t.check_constraint "length(idempotency_key::text) >= 1 AND length(idempotency_key::text) <= 200", name: "bids_idempotency_key_length"
  end

  create_table "item_reviews", force: :cascade do |t|
    t.bigint "item_id", null: false
    t.bigint "admin_id", null: false
    t.string "decision", null: false
    t.text "note"
    t.datetime "created_at", null: false
    t.index ["admin_id"], name: "index_item_reviews_on_admin_id"
    t.index ["item_id", "created_at"], name: "index_item_reviews_on_item_id_and_created_at"
    t.check_constraint "decision::text = 'approved'::text OR note IS NOT NULL", name: "item_reviews_note_unless_approved"
    t.check_constraint "decision::text = ANY (ARRAY['approved'::character varying, 'rejected'::character varying, 'info_requested'::character varying]::text[])", name: "item_reviews_decision_valid"
  end

  create_table "items", force: :cascade do |t|
    t.bigint "seller_id", null: false
    t.string "title", null: false
    t.text "description", null: false
    t.string "category", null: false
    t.string "contact_channel"
    t.bigint "min_price_cents", null: false
    t.string "status", default: "pending_review", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.integer "lock_version", default: 0, null: false
    t.index ["seller_id"], name: "index_items_on_seller_id"
    t.index ["status"], name: "index_items_on_status"
    t.check_constraint "min_price_cents > 0", name: "items_min_price_positive"
    t.check_constraint "status::text = ANY (ARRAY['pending_review'::character varying, 'info_requested'::character varying, 'approved'::character varying, 'rejected'::character varying, 'in_auction'::character varying, 'sold'::character varying, 'withdrawn'::character varying]::text[])", name: "items_status_valid"
  end

  create_table "lot_disqualifications", force: :cascade do |t|
    t.bigint "lot_id", null: false
    t.bigint "user_id", null: false
    t.string "reason", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["lot_id", "user_id"], name: "index_lot_disqualifications_on_lot_id_and_user_id", unique: true
    t.index ["user_id"], name: "index_lot_disqualifications_on_user_id"
  end

  create_table "orders", force: :cascade do |t|
    t.bigint "lot_id", null: false
    t.bigint "buyer_id", null: false
    t.bigint "seller_id", null: false
    t.bigint "amount_cents", null: false
    t.integer "rank", null: false
    t.datetime "offered_at", null: false
    t.datetime "payment_due_at", null: false
    t.string "status", default: "awaiting_payment", null: false
    t.datetime "closed_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["buyer_id"], name: "index_orders_on_buyer_id"
    t.index ["lot_id", "buyer_id"], name: "one_order_per_bidder_and_lot", unique: true
    t.index ["lot_id"], name: "one_open_or_paid_order_per_lot", unique: true, where: "((status)::text = ANY ((ARRAY['awaiting_payment'::character varying, 'paid'::character varying])::text[]))"
    t.index ["seller_id"], name: "index_orders_on_seller_id"
    t.index ["status", "payment_due_at"], name: "index_orders_on_status_and_payment_due_at"
    t.check_constraint "(status::text = 'awaiting_payment'::text) = (closed_at IS NULL)", name: "orders_closed_when_not_waiting"
    t.check_constraint "amount_cents > 0", name: "orders_amount_positive"
    t.check_constraint "rank > 0", name: "orders_rank_positive"
    t.check_constraint "status::text = ANY (ARRAY['awaiting_payment'::character varying, 'paid'::character varying, 'expired'::character varying, 'declined'::character varying]::text[])", name: "orders_status_valid"
  end

  create_table "right_requests", force: :cascade do |t|
    t.bigint "user_id", null: false
    t.string "kind", null: false
    t.text "note"
    t.string "status", default: "pending", null: false
    t.text "reason"
    t.bigint "decided_by_id"
    t.datetime "decided_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["decided_by_id"], name: "index_right_requests_on_decided_by_id"
    t.index ["status"], name: "index_right_requests_on_status"
    t.index ["user_id", "kind"], name: "one_pending_right_request", unique: true, where: "((status)::text = 'pending'::text)"
    t.index ["user_id"], name: "index_right_requests_on_user_id"
    t.check_constraint "(status::text = 'pending'::text) = (decided_at IS NULL) AND (decided_at IS NULL) = (decided_by_id IS NULL)", name: "right_requests_decision_complete"
    t.check_constraint "kind::text = ANY (ARRAY['bidding'::character varying, 'selling'::character varying]::text[])", name: "right_requests_kind_valid"
    t.check_constraint "status::text <> 'rejected'::text OR reason IS NOT NULL", name: "right_requests_rejection_has_reason"
    t.check_constraint "status::text = ANY (ARRAY['pending'::character varying, 'approved'::character varying, 'rejected'::character varying]::text[])", name: "right_requests_status_valid"
  end

  create_table "sessions", force: :cascade do |t|
    t.bigint "user_id", null: false
    t.string "ip_address"
    t.string "user_agent"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["user_id"], name: "index_sessions_on_user_id"
  end

  create_table "users", force: :cascade do |t|
    t.string "email", null: false
    t.string "password_digest", null: false
    t.string "display_name", null: false
    t.boolean "admin", default: false, null: false
    t.datetime "bidding_right_at"
    t.datetime "selling_right_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "full_name"
    t.string "phone"
    t.datetime "identity_verified_at"
    t.index ["email"], name: "index_users_on_email", unique: true
    t.check_constraint "NOT admin OR bidding_right_at IS NULL AND selling_right_at IS NULL", name: "users_admin_holds_no_rights"
    t.check_constraint "email::text = lower(email::text)", name: "users_email_lowercase"
    t.check_constraint "identity_verified_at IS NULL OR full_name IS NOT NULL AND phone IS NOT NULL", name: "users_identity_complete"
  end

  add_foreign_key "auction_lots", "auctions"
  add_foreign_key "auction_lots", "bids", column: "leader_bid_id"
  add_foreign_key "auction_lots", "items"
  add_foreign_key "auction_participants", "auctions"
  add_foreign_key "auction_participants", "users"
  add_foreign_key "auction_participants", "users", column: "invited_by_id"
  add_foreign_key "auction_participants", "users", column: "revoked_by_id"
  add_foreign_key "auctions", "users", column: "created_by_id"
  add_foreign_key "audit_logs", "users", column: "actor_id"
  add_foreign_key "bids", "auction_lots", column: "lot_id"
  add_foreign_key "bids", "users"
  add_foreign_key "item_reviews", "items"
  add_foreign_key "item_reviews", "users", column: "admin_id"
  add_foreign_key "items", "users", column: "seller_id"
  add_foreign_key "lot_disqualifications", "auction_lots", column: "lot_id"
  add_foreign_key "lot_disqualifications", "users"
  add_foreign_key "orders", "auction_lots", column: "lot_id"
  add_foreign_key "orders", "users", column: "buyer_id"
  add_foreign_key "orders", "users", column: "seller_id"
  add_foreign_key "right_requests", "users"
  add_foreign_key "right_requests", "users", column: "decided_by_id"
  add_foreign_key "sessions", "users"
end
