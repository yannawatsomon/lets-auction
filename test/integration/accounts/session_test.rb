# Logging in and out (docs/decision/auth.md): the cookie, how long a login lasts, and failures
# that don't tell a stranger which emails have an account.
require "test_helper"

class Accounts::SessionTest < ActionDispatch::IntegrationTest
  include ActionCable::TestHelper

  # Open WebSockets were identified at connect time, so logout has to close them.
  test "logout disconnects the user's cable connections" do
    log_in
    assert_broadcasts("action_cable/#{user(23).to_gid_param}", 1) { delete accounts_session_path }
  end

  def log_in(email: user(23).email, password: TEST_PASSWORD)
    post accounts_session_path, params: { email:, password: }
  end

  test "log in, then log out" do
    get new_accounts_session_path
    assert_response :success
    assert_select "html[lang=th]"
    assert_select "input[name=email][autocomplete]"
    assert_select "input[name=password][type=password][autocomplete]"

    assert_difference("Session.count", 1) { log_in(email: " #{user(23).email.upcase} ") }
    assert_redirected_to root_path
    follow_redirect!
    assert_select ".accounts-nav", /#{user(23).display_name}/
    get bidding_bids_path
    assert_response :success

    assert_difference("Session.count", -1) { delete accounts_session_path }
    assert_redirected_to root_path
    follow_redirect!
    assert_select ".accounts-nav a[href=?]", new_accounts_session_path
    assert_select ".accounts-nav a[href=?]", new_accounts_registration_path
    get bidding_bids_path
    assert_redirected_to new_accounts_session_path
  end

  test "the session cookie is http only, same-site lax and ends with the session" do
    freeze_time
    log_in
    line = Array(response.headers["set-cookie"]).join("\n").lines.find { |l| l.start_with?("session_id=") }
    assert_match(/httponly/i, line)
    assert_match(/samesite=lax/i, line)
    assert_includes line.downcase, "expires=#{Session::LIFETIME.from_now.utc.httpdate.downcase}"
    assert_not_includes line, "session_id=#{Session.last.id};", "the id is signed, not readable as is"
  end

  test "an admin lands on the auction admin page" do
    log_in(email: user(1).email)
    assert_redirected_to admin_bidding_auctions_path
    follow_redirect!
    assert_response :success
    assert_select ".accounts-nav", /#{user(1).display_name}/
  end

  test "a wrong password and an unknown email look the same" do
    alerts = [ { password: "#{TEST_PASSWORD}x" }, { email: "nobody@example.test" } ].map do |attempt|
      assert_no_difference("Session.count") { log_in(**attempt) }
      assert_response :unprocessable_content
      css_select(".flash.alert").text.strip
    end
    assert_equal alerts.first, alerts.last
    assert_equal "อีเมลหรือรหัสผ่านไม่ถูกต้อง", alerts.first
    assert_select "input[name=email][value=?]", "nobody@example.test"
  end

  test "empty and wrongly shaped parameters are refused without an error page" do
    [ {}, { email: [ "a" ], password: [ "b" ] }, { email: user(23).email } ].each do |params|
      assert_no_difference("Session.count") { post accounts_session_path, params: }
      assert_response :unprocessable_content
    end
  end

  test "an expired session is logged out, and the next login clears it away" do
    old = login(23)
    old.update_columns(created_at: Session::LIFETIME.ago - 1.second)
    get bidding_bids_path
    assert_redirected_to new_accounts_session_path

    log_in
    assert_not Session.exists?(old.id)
  end

  test "logging in forgets what the browser session held before" do
    log_in
    first = session.id.to_s
    delete accounts_session_path
    assert_not_equal first, session.id.to_s
  end

  test "a logged-in user is sent away" do
    login(23)
    get new_accounts_session_path
    assert_redirected_to root_path
    assert_no_difference("Session.count") { log_in(email: user(22).email) }
    assert_redirected_to root_path
  end
end
