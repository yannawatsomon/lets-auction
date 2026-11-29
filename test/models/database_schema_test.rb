# Protects what the bidding and account rules need from the database itself: the check
# constraints, the unique indexes and the foreign keys (docs/decision/bidding.md,
# docs/decision/auth.md, docs/decision/stack.md).
require "test_helper"

class DatabaseSchemaTest < ActiveSupport::TestCase
  CHECKS = {
    "auctions" => %w[auctions_cancel_has_reason auctions_ends_after_starts auctions_english_invite_only
                     auctions_status_valid auctions_type_valid auctions_visibility_valid],
    "auction_lots" => %w[auction_lots_increment_positive auction_lots_max_ten
                         auction_lots_min_price_positive auction_lots_status_valid],
    "auction_participants" => %w[participants_invite_has_inviter participants_source_valid
                                 participants_status_matches_source participants_status_valid],
    "bids" => %w[bids_idempotency_key_length bids_type_valid]
  }.freeze

  def db = ActiveRecord::Base.connection

  test "runs on PostgreSQL" do
    assert_equal "PostgreSQL", db.adapter_name
  end

  test "keeps every check constraint" do
    CHECKS.each { |table, names| assert_equal names, db.check_constraints(table).map(&:name).sort }
  end

  test "keeps the partial unique indexes bidding relies on" do
    [ [ "auction_lots", "one_open_lot_per_item" ], [ "bids", "one_sealed_bid_per_user" ] ].each do |table, name|
      index = db.indexes(table).find { |i| i.name == name }
      assert index&.unique && index.where.present?, name
    end
  end

  test "keeps account emails unique, admins free of rights and sessions tied to a user" do
    assert_equal %w[users_admin_holds_no_rights users_email_lowercase users_identity_complete],
      db.check_constraints("users").map(&:name).sort
    assert db.indexes("users").any? { |i| i.unique && i.columns == [ "email" ] }
    assert_equal [ %w[users user_id] ], db.foreign_keys("sessions").map { |k| [ k.to_table, k.column ] }
  end

  test "keeps the foreign keys and stores audit data as jsonb" do
    pairs = CHECKS.keys.flat_map { |t| db.foreign_keys(t).map { |k| [ k.from_table, k.column ] } }.sort
    assert_equal [ %w[auction_lots auction_id], %w[auction_lots item_id], %w[auction_lots leader_bid_id],
                   %w[auction_participants auction_id], %w[auction_participants invited_by_id],
                   %w[auction_participants revoked_by_id], %w[auction_participants user_id],
                   %w[auctions created_by_id], %w[bids lot_id], %w[bids user_id] ], pairs
    assert_equal "jsonb", db.columns("audit_logs").find { |c| c.name == "data" }.sql_type
  end

  test "keeps what a right request must hold" do
    assert_equal %w[right_requests_decision_complete right_requests_kind_valid right_requests_rejection_has_reason
                    right_requests_status_valid], db.check_constraints("right_requests").map(&:name).sort
    one_waiting = db.indexes("right_requests").find { |i| i.name == "one_pending_right_request" }
    assert one_waiting&.unique && one_waiting.where.present?
    assert_equal [ %w[users decided_by_id], %w[users user_id] ],
      db.foreign_keys("right_requests").map { |k| [ k.to_table, k.column ] }.sort_by(&:last)
  end

  test "keeps what an order and a disqualification must hold" do
    assert_equal %w[orders_amount_positive orders_closed_when_not_waiting orders_rank_positive orders_status_valid],
      db.check_constraints("orders").map(&:name).sort
    unique = db.indexes("orders").select(&:unique).map(&:name).sort
    assert_equal %w[one_open_or_paid_order_per_lot one_order_per_bidder_and_lot], unique
    assert_equal [ %w[users buyer_id], %w[auction_lots lot_id], %w[users seller_id] ],
      db.foreign_keys("orders").map { |k| [ k.to_table, k.column ] }.sort_by(&:last)
    assert db.indexes("lot_disqualifications").any? { |i| i.unique && i.columns == %w[lot_id user_id] }
    assert_equal [ %w[auction_lots lot_id], %w[users user_id] ],
      db.foreign_keys("lot_disqualifications").map { |k| [ k.to_table, k.column ] }.sort_by(&:last)
  end

  test "keeps what an item review must hold" do
    assert_equal %w[item_reviews_decision_valid item_reviews_note_unless_approved],
      db.check_constraints("item_reviews").map(&:name).sort
    assert_equal [ %w[users admin_id], %w[items item_id] ],
      db.foreign_keys("item_reviews").map { |k| [ k.to_table, k.column ] }.sort_by(&:last)
    version = db.columns("items").find { |c| c.name == "lock_version" }
    assert_equal [ "0", false ], [ version&.default, version&.null ]
  end

  test "keeps what an item must hold" do
    assert_equal %w[items_min_price_positive items_status_valid], db.check_constraints("items").map(&:name).sort
    assert_equal [ %w[users seller_id] ], db.foreign_keys("items").map { |k| [ k.to_table, k.column ] }
  end

  test "bidding tables point at users" do
    to_users = %w[auctions auction_participants bids audit_logs].flat_map { |t| db.foreign_keys(t) }
      .select { |k| k.to_table == "users" }.map { |k| [ k.from_table, k.column ] }.sort
    assert_equal [ %w[auction_participants invited_by_id], %w[auction_participants revoked_by_id],
                   %w[auction_participants user_id], %w[auctions created_by_id], %w[audit_logs actor_id],
                   %w[bids user_id] ], to_users
  end

  test "a user with bidding history can't be deleted" do
    auction = Auction.create!(title: "งาน", auction_type: "sealed_first_price", starts_at: 1.day.from_now,
      ends_at: 2.days.from_now, created_by_id: 1)
    lot = auction.add_item!(approved_items.min_by(&:min_price_cents))
    Bid.create!(lot:, user_id: 21, amount: lot.min_price_cents, idempotency_key: "k")

    # The bidder and the admin who created the auction. A failed statement aborts the whole
    # PostgreSQL transaction, so each try gets a savepoint.
    [ 21, 1 ].each do |id|
      assert_raises(ActiveRecord::InvalidForeignKey, "user #{id}") do
        User.transaction(requires_new: true) { user(id).destroy }
      end
    end
  end
end
