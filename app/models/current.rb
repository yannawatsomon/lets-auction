# The logged-in browser for the current request, set by Accounts::Authentication. Every module
# reads the person through Current.user (the `current_user` helper).
class Current < ActiveSupport::CurrentAttributes
  attribute :session
  delegate :user, to: :session, allow_nil: true
end
