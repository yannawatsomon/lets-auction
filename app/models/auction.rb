# An auction event: up to 10 lots that open together (docs/decision/scope.md, bidding.md).
# Admins build it as a draft, then schedule or cancel it. Opening/closing by time is #35.
#
# Connects: items through AuctionItems.
# Rules: lots change only while the auction is a draft, judged under its row lock. Only offerable
#   items are added; scheduling locks them, checks them again and moves them to in_auction.
class Auction < ApplicationRecord
  MAX_LOTS = 10

  # Raised for a rule a user can break; the message is Thai and safe to show.
  class Error < StandardError; end

  enum :auction_type, { sealed_first_price: "sealed_first_price", english: "english" }, validate: true
  enum :visibility, { public: "public", invite_only: "invite_only" }, prefix: :visibility, validate: true
  enum :status, {
    draft: "draft", scheduled: "scheduled", live: "live",
    awaiting_approval: "awaiting_approval", published: "published", cancelled: "cancelled"
  }, default: "draft", validate: true

  has_many :lots, -> { order(:lot_no) }, class_name: "AuctionLot", inverse_of: :auction, dependent: :restrict_with_exception
  has_many :participants, class_name: "AuctionParticipant", dependent: :restrict_with_exception

  before_validation :force_english_invite_only

  validates :title, presence: true, length: { maximum: 200 }
  validates :description, length: { maximum: 2000 }
  validates :starts_at, :ends_at, :created_by_id, presence: true
  validate :ends_after_starts
  validate :only_draft_is_editable, on: :update
  validate :type_fixed_once_lots_exist, on: :update

  # Auctions a buyer can see listed: sealed events that are open or announced.
  # English events stay invisible except to invited buyers and admins.
  scope :listed_for_buyers, -> { sealed_first_price.where(status: %w[scheduled live awaiting_approval published]) }

  def created_by = User.find_by(id: created_by_id)

  def visible_to?(user)
    return true if user&.admin? && !draft?
    return false if draft? || cancelled?
    return true if sealed_first_price?

    user.present? && participants.where(user_id: user.id).where.not(status: "revoked").exists?
  end
  def lots_full? = lots.size >= MAX_LOTS

  # Item ids already in this auction, for the "add item" list.
  def item_ids = lots.map(&:item_id)

  def add_item!(item, bid_increment_cents: nil)
    lot = while_draft do
      raise Error, "ใส่ได้เฉพาะสินค้าที่ Approve แล้ว ของผู้ขายที่ยังมีสิทธิ์ขาย" unless AuctionItems.offerable?(item)
      raise Error, "งานนี้มีสินค้าครบ #{MAX_LOTS} ชิ้นแล้ว" if lots_full?
      raise Error, "สินค้านี้อยู่ในงานนี้แล้ว" if item_ids.include?(item.id)

      lots.create!(
        item_id: item.id,
        lot_no: next_lot_no,
        min_price_cents: item.min_price_cents,
        bid_increment_cents: english? ? bid_increment_cents : nil
      )
    end
    lots.reset
    lot
  rescue ActiveRecord::RecordNotUnique
    # Another admin took the lot number or the item at the same moment; the DB indexes win.
    raise Error, "สินค้านี้อยู่ในงานอื่นที่ยังไม่จบ หรือมีการแก้ไขพร้อมกัน ลองใหม่อีกครั้ง"
  rescue ActiveRecord::StatementInvalid => e
    raise unless e.message.include?("auction_lots_max_ten")
    raise Error, "งานนี้มีสินค้าครบ #{MAX_LOTS} ชิ้นแล้ว"
  end

  def remove_lot!(lot)
    while_draft { lot.destroy! }
    lots.reset
  end

  def schedule!(now: Time.current)
    with_lock do
      raise Error, "เผยแพร่ได้เฉพาะงานที่ยังเป็นร่าง" unless draft?
      raise Error, "ต้องมีสินค้าอย่างน้อย 1 ชิ้น" if lots.empty?
      raise Error, "เวลาเริ่มต้องอยู่ในอนาคต" unless starts_at > now
      if english? && lots.any? { |l| l.bid_increment_cents.blank? }
        raise Error, "ทุกล็อตแบบ English ต้องกำหนดขั้นบิดขั้นต่ำ"
      end
      # The seller may have withdrawn an item, or lost the right to sell, while the auction was a
      # draft. The items stay locked until this commits, so a withdrawal waits or has happened.
      items = AuctionItems.locked(lots.map(&:item_id))
      gone = lots.reject { |l| AuctionItems.offerable?(items[l.item_id]) }
      if gone.any?
        raise Error, "ล็อต #{gone.map(&:lot_no).join(', ')} ไม่พร้อมแล้ว (สินค้าถูกถอน ไม่ได้ Approve หรือผู้ขายไม่มีสิทธิ์ขาย) เอาออกก่อนเผยแพร่"
      end

      update_columns(status: "scheduled", scheduled_at: now, updated_at: now)
      lots.each { |l| AuctionItems.mark_in_auction!(items[l.item_id]) }
    end
    # Open and close on time (#35). The sweep job in config/recurring.yml is the safety net.
    Bidding::AuctionOpenJob.set(wait_until: starts_at).perform_later(id)
    Bidding::AuctionCloseJob.set(wait_until: ends_at).perform_later(id)
    true
  end

  def cancel!(reason:, now: Time.current)
    raise Error, "ต้องระบุเหตุผลการยกเลิก" if reason.to_s.strip.empty?
    raise Error, "เหตุผลยาวเกิน 500 ตัวอักษร" if reason.to_s.strip.length > 500

    with_lock do
      raise Error, "ยกเลิกได้เฉพาะงานที่ยังไม่เริ่ม" unless draft? || scheduled?

      lots.each do |l|
        l.update!(status: "cancelled")
        AuctionItems.release!(l.item)
      end
      update_columns(status: "cancelled", cancel_reason: reason.strip, cancelled_at: now, updated_at: now)
    end
  end

  private

  # Runs a change to the lots with the auction's row locked and read again, as schedule! does, so
  # no lot is added to or taken from an auction that is being scheduled: its item would be left
  # out of in_auction, or in it with no lot to release it. A savepoint of its own, so a refused
  # insert leaves a surrounding transaction usable.
  def while_draft
    transaction(requires_new: true) do
      # Locked and read apart from this object, which may hold changes that were never saved.
      raise Error, "แก้ไขได้เฉพาะงานที่ยังเป็นร่าง" unless self.class.lock.find(id).draft?

      lots.reset
      yield
    end
  end

  def next_lot_no
    ((1..MAX_LOTS).to_a - lots.map(&:lot_no)).first
  end

  def force_english_invite_only
    self.visibility = "invite_only" if english?
  end

  def ends_after_starts
    return if starts_at.blank? || ends_at.blank?

    errors.add(:ends_at, "ต้องหลังเวลาเริ่ม") unless ends_at > starts_at
  end

  def only_draft_is_editable
    return if status_was == "draft"
    return if (changed - %w[status updated_at]).empty?

    errors.add(:base, "แก้ไขได้เฉพาะงานที่ยังเป็นร่าง")
  end

  def type_fixed_once_lots_exist
    return unless auction_type_changed? && lots.exists?

    errors.add(:auction_type, "เปลี่ยนวิธีประมูลไม่ได้เมื่อมีสินค้าในงานแล้ว")
  end
end
