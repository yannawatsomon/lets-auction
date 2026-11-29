# One logged-in browser (docs/decision/auth.md). The browser holds only this row's id, in a signed
# cookie; deleting the row logs that browser out.
#
# Connects: Accounts::Authentication creates and reads it; the cable connection reads it.
# Rules: a login lasts LIFETIME from when it was made, however much it is used.
class Session < ApplicationRecord
  LIFETIME = 14.days

  belongs_to :user

  scope :active, -> { where(created_at: LIFETIME.ago..) }
  scope :expired, -> { where(created_at: ...LIFETIME.ago) }

  # The live session a cookie names, or nil: no cookie, unknown id or older than LIFETIME.
  def self.resume(id) = id && active.find_by(id:)
end
