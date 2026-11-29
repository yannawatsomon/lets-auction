# Guessing passwords and making accounts in bulk (docs/decision/auth.md): login is limited per IP
# and per email, sign-up per IP.
require "test_helper"

class Accounts::RateLimitTest < ActionDispatch::IntegrationTest
  def log_in(email: user(23).email, password: TEST_PASSWORD, ip: "203.0.113.1")
    post accounts_session_path, params: { email:, password: }, headers: { "REMOTE_ADDR" => ip }
  end

  def sign_up(n)
    post accounts_registration_path, params: { user: { email: "p#{n}@example.test", display_name: "ก",
      password: TEST_PASSWORD, password_confirmation: TEST_PASSWORD } }
  end

  def assert_limited(form_path)
    assert_redirected_to form_path
    assert_match "บ่อยเกินไป", flash[:alert]
  end

  test "the 11th login from one IP is refused, even with the right password" do
    10.times { |i| log_in(email: "nobody#{i}@example.test", password: "#{TEST_PASSWORD}x") }
    assert_response :unprocessable_content
    assert_no_difference("Session.count") { log_in }
    assert_limited new_accounts_session_path
  end

  test "one email is limited across IPs, and other emails still work" do
    10.times { |i| log_in(email: " #{user(23).email.upcase}", password: "#{TEST_PASSWORD}x", ip: "203.0.113.#{i + 10}") }
    assert_no_difference("Session.count") { log_in(ip: "203.0.113.99") }
    assert_limited new_accounts_session_path
    assert_difference("Session.count", 1) { log_in(email: user(22).email, ip: "203.0.113.99") }
  end

  test "the login limits pass with time" do
    10.times { log_in(password: "#{TEST_PASSWORD}x") }
    travel 16.minutes
    assert_difference("Session.count", 1) { log_in }
  end

  # Runs the block as production runs behind Railway: every request arrives from the proxy, and
  # the visitor's address is in the header Railway sets.
  def behind_railway
    original = Rails.configuration.x.client_ip_header
    Rails.configuration.x.client_ip_header = "X-Real-IP"
    yield
  ensure
    Rails.configuration.x.client_ip_header = original
  end

  def from_visitor(address, email: user(23).email, password: TEST_PASSWORD)
    post accounts_session_path, params: { email:, password: },
      headers: { "REMOTE_ADDR" => "100.64.0.2", "X-Real-IP" => address }
  end

  test "behind the proxy the limit counts each visitor, not the proxy" do
    behind_railway do
      10.times { |i| from_visitor("198.51.100.1", email: "nobody#{i}@example.test") }
      assert_no_difference("Session.count") { from_visitor("198.51.100.1") }
      assert_limited new_accounts_session_path
      assert_difference("Session.count", 1) { from_visitor("198.51.100.2") }
      assert_equal "198.51.100.2", Session.order(:id).last.ip_address
    end
  end

  test "behind the proxy sign-ups are counted per visitor too" do
    behind_railway do
      11.times do |n|
        post accounts_registration_path, params: { user: { email: "v#{n}@example.test", display_name: "ก",
          password: TEST_PASSWORD, password_confirmation: TEST_PASSWORD } }, headers: { "X-Real-IP" => "198.51.100.#{n}" }
        sign_out
      end
      assert_equal 11, User.where("email LIKE 'v%@example.test'").count
    end
  end

  test "without that proxy the header is ignored, so nobody can invent an address" do
    10.times { |i| from_visitor("198.51.100.#{i}", email: "nobody#{i}@example.test") }
    assert_no_difference("Session.count") { from_visitor("198.51.100.99") }
    assert_limited new_accounts_session_path
  end

  test "the 11th sign-up from one IP creates nothing" do
    10.times do |n|
      sign_up(n)
      sign_out
    end
    assert_no_difference("User.count") { sign_up(10) }
    assert_limited new_accounts_registration_path
  end
end
