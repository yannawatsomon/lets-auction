# Who is making this request (docs/decision/auth.md).
#
# Connects: included by ApplicationController. Reads and writes Session rows and the signed
#   session_id cookie; Current.user is what every module reads. The cable connection uses the same
#   lookup (app/channels/application_cable/connection.rb).
# Rules: pages are public unless they call require_login or check a right themselves. A login ends
#   after Session::LIFETIME, at logout, or when the password changes.
module Accounts
  module Authentication
    extend ActiveSupport::Concern

    included do
      before_action :resume_session
      helper_method :current_user
    end

    private

    def current_user = Current.user

    def resume_session
      Current.session = Session.resume(cookies.signed[:session_id])
    end

    def require_login
      return if current_user

      message = I18n.t("accounts.login_required", locale: :th)
      respond_to do |f|
        f.html do
          # Where to come back to: the page asked for, or for a button the page it was on.
          remember_return_path(request.get? || request.head? ? request.fullpath : url_from(request.referer))
          redirect_to new_accounts_session_path, alert: message
        end
        f.json { render json: { error: "login_required", message: }, status: :unauthorized }
      end
    end

    # The visitor's address, for the per-address limits and the session row. A header is believed
    # only where the configuration names one, because a proxy there overwrites it.
    def client_ip
      header = Rails.configuration.x.client_ip_header
      (header && request.headers[header].presence) || request.remote_ip
    end

    # The session cookie holds about 4 KB, so a longer address is forgotten instead of raising.
    # Callers pass only addresses on this site.
    def remember_return_path(path)
      session[:return_to] = (path if path && path.bytesize <= 2048)
    end

    # Logs `user` in on this browser. The old browser session is thrown away, so nothing planted in
    # it before the login carries over.
    def start_new_session_for(user)
      reset_session
      user.sessions.expired.delete_all
      Current.session = user.sessions.create!(user_agent: request.user_agent, ip_address: client_ip)
      cookies.signed[:session_id] = { value: Current.session.id, httponly: true, same_site: :lax,
        expires: Session::LIFETIME }
    end

    def terminate_session
      # A WebSocket keeps the identity it connected with, so close this person's connections.
      ActionCable.server.remote_connections.where(current_user:).disconnect if current_user
      Current.session&.destroy
      Current.session = nil
      cookies.delete(:session_id)
      reset_session
    end
  end
end
