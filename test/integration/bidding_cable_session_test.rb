# The cable connection reads the session id from the signed cookie. This checks the real cookie
# the login sets can be read that way (the connection tests write their own).
require "test_helper"

class BiddingCableSessionTest < ActionDispatch::IntegrationTest
  test "the cookie set by logging in leads to the cable user" do
    post accounts_session_path, params: { email: user(21).email, password: TEST_PASSWORD }
    env = Rails.application.env_config.merge("HTTP_COOKIE" => "session_id=#{CGI.escape(cookies["session_id"])}")
    id = ActionDispatch::Request.new(env).cookie_jar.signed[:session_id]
    assert_equal user(21), Session.active.find(id).user
  end
end
