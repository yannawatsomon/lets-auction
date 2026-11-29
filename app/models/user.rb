# One account (docs/specs/2026-11-28-foundation-design.md, PR 2; docs/decision/auth.md).
#
# Connects: has many Session rows (one per logged-in browser), the Item rows it sells and its
#   RightRequest rows. Bidding and selling code asks admin?, bidding_right? and selling_right?.
#   The mock identity page calls verify_identity. Sample accounts: Accounts::SampleUsers.
# Rules: email is unique, stored trimmed and lowercased. One account may hold the bidding right,
#   the selling right or both; an admin account holds neither. A right is the time it was granted
#   (nil: not held). A new password ends every session. A verified identity is a name and a Thai
#   mobile number; nothing checks them (a class demo).
class User < ApplicationRecord
  PASSWORD_MIN = 8 # the 72-byte maximum comes from has_secure_password
  FULL_NAME_MAX = 100

  has_secure_password
  has_many :sessions, dependent: :delete_all
  # No dependent option: the database refuses to delete a user who has items.
  has_many :items, foreign_key: :seller_id, inverse_of: :seller
  has_many :right_requests # nor one who has asked for a right, or who reviewed an item

  normalizes :email, with: ->(email) { email.strip.downcase }
  normalizes :display_name, with: ->(name) { name.strip }
  # A form or a console edit may carry null bytes, which PostgreSQL refuses to store.
  normalizes :full_name, with: ->(name) { name.delete("\u0000").strip.presence }
  normalizes :phone, with: ->(phone) { phone.delete("\u0000").strip.presence }

  validates :email, presence: true, uniqueness: true, length: { maximum: 254 },
    format: { with: URI::MailTo::EMAIL_REGEXP, allow_blank: true }
  validates :display_name, presence: true, length: { maximum: 60 }
  validates :password, length: { minimum: PASSWORD_MIN }, allow_nil: true
  validate :admin_holds_no_rights
  validates :full_name, presence: true, length: { maximum: FULL_NAME_MAX }, on: :identity
  validate :phone_is_thai_mobile, on: :identity

  # Someone who knew the old password must not stay logged in.
  after_update { sessions.delete_all if saved_change_to_password_digest? }

  def bidding_right? = bidding_right_at.present?

  def selling_right? = selling_right_at.present?

  # By the name a right request uses (RightRequest::KINDS).
  def holds_right?(kind)
    case kind
    when "bidding" then bidding_right?
    when "selling" then selling_right?
    else false
    end
  end

  def identity_verified? = identity_verified_at.present?

  # The mock identity step: a name and a Thai mobile number verify the account at once. Returns
  # false with errors and saves nothing. A later edit keeps the first verification time.
  def verify_identity(full_name:, phone:, now: Time.current)
    self.full_name = full_name
    self.phone = phone
    self.phone = ThaiPhoneNumber.normalize(self.phone) || self.phone
    return false unless valid?(:identity)

    self.identity_verified_at ||= now
    save(context: :identity)
  end

  private

  def phone_is_thai_mobile
    errors.add(:phone, :not_thai_mobile) unless ThaiPhoneNumber.valid?(phone)
  end

  def admin_holds_no_rights
    return unless admin? && (bidding_right_at || selling_right_at)

    errors.add(:admin, "account cannot hold the bidding or selling right") # only seen in a console
  end
end
