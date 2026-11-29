# One account (docs/specs/2026-11-28-foundation-design.md, PR 2; docs/decision/auth.md).
#
# Connects: has many Session rows (one per logged-in browser) and the Item rows it sells. Bidding,
#   selling and onboarding code asks admin?, bidding_right? and selling_right?. Sample accounts:
#   Accounts::SampleUsers.
# Rules: email is unique, stored trimmed and lowercased. One account may hold the bidding right,
#   the selling right or both; an admin account holds neither. A right is the time it was granted
#   (nil: not held). A new password ends every session.
class User < ApplicationRecord
  PASSWORD_MIN = 8 # the 72-byte maximum comes from has_secure_password

  has_secure_password
  has_many :sessions, dependent: :delete_all
  # No dependent option: the database refuses to delete a user who has items.
  has_many :items, foreign_key: :seller_id, inverse_of: :seller

  normalizes :email, with: ->(email) { email.strip.downcase }
  normalizes :display_name, with: ->(name) { name.strip }

  validates :email, presence: true, uniqueness: true, length: { maximum: 254 },
    format: { with: URI::MailTo::EMAIL_REGEXP, allow_blank: true }
  validates :display_name, presence: true, length: { maximum: 60 }
  validates :password, length: { minimum: PASSWORD_MIN }, allow_nil: true
  validate :admin_holds_no_rights

  # Someone who knew the old password must not stay logged in.
  after_update { sessions.delete_all if saved_change_to_password_digest? }

  def bidding_right? = bidding_right_at.present?

  def selling_right? = selling_right_at.present?

  private

  def admin_holds_no_rights
    return unless admin? && (bidding_right_at || selling_right_at)

    errors.add(:admin, "account cannot hold the bidding or selling right") # only seen in a console
  end
end
