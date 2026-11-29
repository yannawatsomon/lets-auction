module ApplicationCable
  # Who is on the other end of a WebSocket: the account of the live session named by the signed
  # session_id cookie, as in Accounts::Authentication. Anyone else connects anonymously and every
  # bidding subscription refuses them.
  class Connection < ActionCable::Connection::Base
    identified_by :current_user

    def connect
      self.current_user = Session.resume(cookies.signed[:session_id])&.user
    end
  end
end
