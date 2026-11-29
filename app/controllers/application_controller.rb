# Base of every controller: browser support, who is logged in (Accounts::Authentication) and the
# error shape modules share.
class ApplicationController < ActionController::Base
  include Accounts::Authentication

  # Only allow modern browsers supporting webp images, web push, badges, import maps, CSS nesting, and CSS :has.
  allow_browser versions: :modern

  # Changes to the importmap will invalidate the etag for HTML responses
  stale_when_importmap_changes

  private

  # One error shape for the whole app: { "error": "snake_code", "message": "<Thai>" }.
  def render_participation_error(e, fallback_path)
    respond_to do |f|
      f.html { redirect_to fallback_path, alert: e.message }
      f.json { render json: { error: e.code, message: e.message }, status: e.http_status }
    end
  end
end
