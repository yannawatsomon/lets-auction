# Who may bid in an auction (issue #29, docs/decision/bidding.md).
#
# Sealed: a user registers themself. English: an admin invites a user, the user accepts.
# Connects: BuyerStanding (who may bid); the bid services read the row this leaves.
# Rules: joining needs the bidding right and no item of one's own in the auction, checked at
#   registration, invite and accept. The bid services check the right again on each bid.
class AuctionParticipant < ApplicationRecord
  # A rule the user broke. `code` goes into `{ error:, message: }`; the message is Thai.
  class Error < StandardError
    attr_reader :code, :http_status

    def initialize(code, message, http_status = :unprocessable_content)
      @code = code
      @http_status = http_status
      super(message)
    end
  end

  belongs_to :auction

  enum :source, { registered: "registered", invited: "invited" }, prefix: :via, validate: true
  enum :status, { registered: "registered", invited: "invited", accepted: "accepted", revoked: "revoked" }, validate: true

  validates :user_id, presence: true
  validates :user_id, uniqueness: { scope: :auction_id }

  scope :active, -> { where(status: %w[registered accepted]) }

  def user = User.find_by(id: user_id)
  def invited_by = User.find_by(id: invited_by_id)

  # Can this participant bid right now (as far as participation goes)?
  def can_bid? = auction.english? ? accepted? : registered?

  class << self
    def register!(auction:, user:, now: Time.current)
      raise Error.new("not_sealed", "งานนี้เป็นแบบเชิญเท่านั้น ลงทะเบียนเองไม่ได้", :forbidden) unless auction.sealed_first_price?
      ensure_open!(auction, now)
      check_may_join!(auction, user)

      existing = find_by(auction:, user_id: user.id)
      return existing if existing&.registered?
      raise Error.new("registration_revoked", "สิทธิ์เข้าร่วมงานนี้ถูกยกเลิกแล้ว ติดต่อแอดมิน", :forbidden) if existing

      create!(auction:, user_id: user.id, source: "registered", status: "registered")
    rescue ActiveRecord::RecordNotUnique
      find_by!(auction:, user_id: user.id) # a double click won the race; same result
    end

    def invite!(auction:, user:, admin:, now: Time.current)
      raise Error.new("not_english", "เชิญได้เฉพาะงานแบบ English", :unprocessable_content) unless auction.english?
      raise Error.new("auction_started", "เชิญได้เฉพาะก่อนงานเริ่ม", :conflict) unless auction.draft? || auction.scheduled?
      raise Error.new("auction_started", "เชิญได้เฉพาะก่อนงานเริ่ม", :conflict) unless now < auction.starts_at
      check_may_join!(auction, user)

      existing = find_by(auction:, user_id: user.id)
      if existing
        return existing unless existing.revoked?

        existing.update!(status: "invited", invited_by_id: admin.id, revoked_at: nil, revoked_by_id: nil,
          accepted_at: nil)
        return existing
      end

      create!(auction:, user_id: user.id, source: "invited", status: "invited", invited_by_id: admin.id)
    rescue ActiveRecord::RecordNotUnique
      find_by!(auction:, user_id: user.id)
    end

    # Users an admin may invite to this English auction (for the invite list).
    def invitable_users(auction)
      taken = where(auction:).where.not(status: "revoked").pluck(:user_id)
      sellers = auction.lots.filter_map { |l| l.item&.seller_id }
      BuyerStanding.eligible_users.where.not(id: taken + sellers).order(:id).to_a
    end

    # Why `user` can't register for (sealed) or be invited to (English) `auction`, or nil.
    # Used to tell the user before they press anything (SPEC UX: "บอกสิทธิ์ก่อนกด").
    def ineligibility(auction:, user:)
      check_may_join!(auction, user)
      nil
    rescue Error => e
      e
    end

    private

    def ensure_open!(auction, now)
      open = (auction.scheduled? || auction.live?) && now < auction.ends_at
      raise Error.new("registration_closed", "งานนี้ปิดรับลงทะเบียนแล้ว", :conflict) unless open
    end

    def check_may_join!(auction, user)
      raise Error.new("bidding_right_required", "บัญชีนี้ยังไม่มีสิทธิ์ประมูล ขอได้ที่หน้า “สิทธิ์ของฉัน”", :forbidden) unless BuyerStanding.may_bid?(user)
      if auction.lots.any? { |l| l.item&.seller_id == user.id }
        raise Error.new("own_item", "เข้าร่วมงานที่มีสินค้าของคุณเองไม่ได้", :forbidden)
      end
    end
  end

  def accept!(user:, now: Time.current)
    raise Error.new("not_found", "ไม่พบคำเชิญ", :not_found) unless user_id == user&.id
    return self if accepted?
    raise Error.new("invitation_revoked", "คำเชิญนี้ถูกยกเลิกแล้ว", :conflict) unless invited?

    open = (auction.scheduled? || auction.live?) && now < auction.ends_at
    raise Error.new("registration_closed", "งานนี้ปิดรับแล้ว", :conflict) unless open

    self.class.send(:check_may_join!, auction, user)
    update!(status: "accepted", accepted_at: now)
  end

  def revoke!(admin:, now: Time.current)
    raise Error.new("auction_started", "ยกเลิกสิทธิ์ได้เฉพาะก่อนงานเริ่ม", :conflict) unless (auction.draft? || auction.scheduled?) && now < auction.starts_at
    return self if revoked?

    update!(status: "revoked", revoked_at: now, revoked_by_id: admin.id)
  end
end
