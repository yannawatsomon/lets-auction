# Who may join an auction and how invitations change state (docs/decision/bidding.md).
require "test_helper"

class AuctionParticipantTest < ActiveSupport::TestCase
  # Sample users 21–26 hold the bidding right (db/sample_users.yml), sellers and admins don't.
  def admin = user(1)
  def buyer_a = user(21)
  def buyer_b = user(22)
  def buyer_c = user(23)
  def seller = user(11)
  def without_right = user(25).tap { |u| u.update!(bidding_right_at: nil) }

  def auction(type: "sealed_first_price", schedule: true)
    a = Auction.create!(title: "งาน", auction_type: type, starts_at: 1.day.from_now, ends_at: 2.days.from_now, created_by_id: 1)
    busy = AuctionLot.where(status: AuctionLot::OPEN_STATUSES).pluck(:item_id)
    pool = approved_items.reject { |i| busy.include?(i.id) }
    item = type == "english" ? pool.max_by(&:min_price_cents) : pool.min_by(&:min_price_cents)
    a.add_item!(item, bid_increment_cents: (type == "english" ? 20_000_000 : nil))
    a.schedule! if schedule
    a
  end

  def assert_code(code, &)
    e = assert_raises(AuctionParticipant::Error, &)
    assert_equal code, e.code
    e
  end

  # --- sealed: the bidding right is enough ----------------------------------------------

  test "sealed: any user with the right registers, onboarded or not" do
    a = auction
    (21..26).each do |id|
      p = AuctionParticipant.register!(auction: a, user: user(id))
      assert p.registered?
      assert p.can_bid?
    end
  end

  test "sealed: no right, a seller without it and an admin are refused" do
    a = auction
    [ without_right, seller, admin, nil ].each do |u|
      assert_code("bidding_right_required") { AuctionParticipant.register!(auction: a, user: u) }
    end
    assert_equal 0, a.participants.count
  end

  test "removing the right keeps the participant row" do
    a = auction
    p = AuctionParticipant.register!(auction: a, user: buyer_c)
    buyer_c.update!(bidding_right_at: nil)
    assert p.reload.registered?
  end

  test "sealed: registering twice returns the same row" do
    a = auction
    first = AuctionParticipant.register!(auction: a, user: buyer_c)
    assert_equal first, AuctionParticipant.register!(auction: a, user: buyer_c)
    assert_equal 1, a.participants.count
  end

  test "sealed: draft, cancelled or ended auctions are closed" do
    assert_code("registration_closed") { AuctionParticipant.register!(auction: auction(schedule: false), user: buyer_c) }
    a = auction
    assert_code("registration_closed") { AuctionParticipant.register!(auction: a, user: buyer_c, now: a.ends_at) }
    a.cancel!(reason: "ทดสอบ")
    assert_code("registration_closed") { AuctionParticipant.register!(auction: a.reload, user: buyer_c) }
  end

  test "sealed: a revoked buyer can't re-register" do
    a = auction
    AuctionParticipant.register!(auction: a, user: buyer_c).revoke!(admin: admin)
    assert_code("registration_revoked") { AuctionParticipant.register!(auction: a, user: buyer_c) }
  end

  test "english auctions can't be self-registered" do
    assert_code("not_sealed") { AuctionParticipant.register!(auction: auction(type: "english"), user: buyer_a) }
  end

  # --- english: the admin invites users who hold the right -------------------------------

  test "english: a user with the right is invited, accepts, can bid" do
    a = auction(type: "english")
    inv = AuctionParticipant.invite!(auction: a, user: buyer_a, admin: admin)
    assert inv.invited?
    assert_not inv.can_bid?
    inv.accept!(user: buyer_a)
    assert inv.reload.accepted?
    assert inv.can_bid?
  end

  test "english: invite needs the right" do
    a = auction(type: "english")
    [ without_right, seller, nil ].each do |u|
      assert_code("bidding_right_required") { AuctionParticipant.invite!(auction: a, user: u, admin: admin) }
    end
    assert_equal 0, a.participants.count
  end

  test "english: an invited user whose right was removed can't accept" do
    inv = AuctionParticipant.invite!(auction: auction(type: "english"), user: buyer_a, admin: admin)
    buyer_a.update!(bidding_right_at: nil)
    assert_code("bidding_right_required") { inv.accept!(user: buyer_a) }
    assert inv.reload.invited?
  end

  # --- own item: one account may hold both rights ----------------------------------------

  test "one account with both rights can't join its own item's auction" do
    sealed = auction
    english = auction(type: "english")
    [ sealed, english ].each { |a| a.lots.first.item.seller.update!(bidding_right_at: Time.current) }

    owner = sealed.lots.first.item.seller
    assert_code("own_item") { AuctionParticipant.register!(auction: sealed, user: owner) }
    owner = english.lots.first.item.seller
    assert_code("own_item") { AuctionParticipant.invite!(auction: english, user: owner, admin: admin) }
    assert_not_includes AuctionParticipant.invitable_users(english).map(&:id), owner.id
  end

  test "an invited user whose item was added afterwards can't accept" do
    a = auction(type: "english", schedule: false)
    theirs = approved_items.find { |i| i.seller_id != a.lots.first.item.seller_id }
    owner = theirs.seller
    owner.update!(bidding_right_at: Time.current)
    invitation = AuctionParticipant.invite!(auction: a, user: owner, admin: admin)
    a.add_item!(theirs, bid_increment_cents: 20_000_000)
    a.schedule!

    assert_code("own_item") { invitation.accept!(user: owner) }
  end

  test "english: invite works on a draft, not after the start" do
    assert AuctionParticipant.invite!(auction: auction(type: "english", schedule: false), user: buyer_a, admin: admin)
    a = auction(type: "english")
    assert_code("auction_started") { AuctionParticipant.invite!(auction: a, user: buyer_a, admin: admin, now: a.starts_at) }
  end

  test "english: the invite list is the users with the right, not yet invited" do
    a = auction(type: "english")
    without_right
    assert_equal [ 21, 22, 23, 24, 26 ], AuctionParticipant.invitable_users(a).map(&:id)
    AuctionParticipant.invite!(auction: a, user: buyer_a, admin: admin)
    assert_equal [ 22, 23, 24, 26 ], AuctionParticipant.invitable_users(a).map(&:id)
  end

  test "english: only the invited buyer can accept, and not after revoke" do
    a = auction(type: "english")
    inv = AuctionParticipant.invite!(auction: a, user: buyer_a, admin: admin)
    assert_code("not_found") { inv.accept!(user: buyer_b) }
    inv.revoke!(admin: admin)
    assert_code("invitation_revoked") { inv.accept!(user: buyer_a) }
  end

  test "english: revoked buyer can be re-invited" do
    a = auction(type: "english")
    inv = AuctionParticipant.invite!(auction: a, user: buyer_a, admin: admin)
    inv.revoke!(admin: admin)
    again = AuctionParticipant.invite!(auction: a, user: buyer_a, admin: admin)
    assert again.invited?
    assert_equal 1, a.participants.count
  end

  test "revoke is refused once the auction has started" do
    a = auction
    p = AuctionParticipant.register!(auction: a, user: buyer_c)
    assert_code("auction_started") { p.revoke!(admin: admin, now: a.starts_at + 1.minute) }
  end

  test "database keeps status consistent with source and one row per user" do
    a = auction
    p = AuctionParticipant.register!(auction: a, user: buyer_c)
    # A failed statement aborts the whole PostgreSQL transaction, so this one gets a savepoint
    # and the test can keep using the database.
    assert_raises(ActiveRecord::StatementInvalid) do
      AuctionParticipant.transaction(requires_new: true) { p.update_columns(status: "accepted") }
    end
    dup = AuctionParticipant.new(auction: a, user_id: buyer_c.id, source: "registered", status: "registered")
    assert_raises(ActiveRecord::RecordNotUnique) { dup.save!(validate: false) }
  end

  test "visibility: english is hidden from people who aren't invited" do
    a = auction(type: "english")
    assert_not a.visible_to?(nil)
    assert_not a.visible_to?(buyer_a)
    assert a.visible_to?(admin)
    AuctionParticipant.invite!(auction: a, user: buyer_a, admin: admin)
    assert a.visible_to?(buyer_a)
    assert auction.visible_to?(nil)
    assert_not auction(schedule: false).visible_to?(buyer_c)
  end
end
