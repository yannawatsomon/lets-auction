# Signing up (docs/specs/2026-11-28-foundation-design.md, PR 2): a new account starts with no
# rights, and every refusal is explained in Thai.
require "test_helper"

class Accounts::RegistrationTest < ActionDispatch::IntegrationTest
  def sign_up(**attributes)
    user = { email: "p@example.test", display_name: "ผู้ใช้ใหม่", password: TEST_PASSWORD,
      password_confirmation: TEST_PASSWORD }.merge(attributes)
    post accounts_registration_path, params: { user: }
  end

  # The error list has no English word and no missing translation in it.
  def assert_refused_in_thai(*messages)
    assert_response :unprocessable_content
    assert_no_match(/translation missing/i, response.body)
    errors = css_select(".accounts-errors").text
    messages.each { |message| assert_includes errors, message }
    assert_no_match(/[A-Za-z]{3,}/, errors)
  end

  test "the sign-up page is in Thai with every field ready for a password manager" do
    get new_accounts_registration_path
    assert_response :success
    assert_select "html[lang=th]"
    assert_select "h1", "สมัครสมาชิก"
    %w[email display_name password password_confirmation].each do |field|
      assert_select "input[name=?][autocomplete]", "user[#{field}]"
    end
  end

  test "sign up creates an account with no rights and logs in" do
    assert_difference "User.count", 1 do
      sign_up(admin: "1", bidding_right_at: Time.current, selling_right_at: Time.current)
    end
    account = User.find_by!(email: "p@example.test")
    assert_equal [ false, false, false ], [ account.admin?, account.bidding_right?, account.selling_right? ]
    assert_equal 1, account.sessions.count
    assert_redirected_to root_path
    follow_redirect!
    assert_select ".accounts-nav", /ผู้ใช้ใหม่/
    assert_select ".flash.notice", /สมัครสมาชิกแล้ว/
  end

  test "a taken email in another case says so in Thai" do
    assert_no_difference([ "User.count", "Session.count" ]) { sign_up(email: "  #{user(23).email.upcase} ") }
    assert_refused_in_thai "อีเมล ถูกใช้แล้ว"
  end

  test "a second submit that loses the race gets the same message" do
    # Stands in for the other request: it saves the same email between validation and insert.
    rival = lambda do |record|
      User.insert!({ email: record.email, display_name: "ก่อน", password_digest: SecureRandom.hex })
    end
    User.set_callback(:save, :before, rival)
    sign_up
    assert_refused_in_thai "อีเมล ถูกใช้แล้ว"
    assert_equal 0, Session.count
  ensure
    User.skip_callback(:save, :before, rival)
  end

  test "bad passwords answer in Thai" do
    [
      [ "a" * 7, "a" * 7, "รหัสผ่าน ต้องมีอย่างน้อย 8 ตัวอักษร" ],
      [ "", "", "รหัสผ่าน ต้องไม่ว่าง" ],
      [ "ก" * 25, "ก" * 25, "รหัสผ่าน ยาวเกินไป" ],
      [ TEST_PASSWORD, "#{TEST_PASSWORD}x", "ยืนยันรหัสผ่าน ไม่ตรงกับรหัสผ่าน" ]
    ].each do |password, password_confirmation, message|
      assert_no_difference("User.count") { sign_up(password:, password_confirmation:) }
      assert_refused_in_thai message
    end
  end

  test "empty and malformed fields answer in Thai" do
    sign_up(email: "", display_name: " ")
    assert_refused_in_thai "อีเมล ต้องไม่ว่าง", "ชื่อที่แสดง ต้องไม่ว่าง"
    sign_up(email: "not-an-email", display_name: "ก" * 61)
    assert_refused_in_thai "อีเมล ไม่ถูกต้อง", "ชื่อที่แสดง ยาวเกินไป"
    assert_select "input[name=?][value=?]", "user[email]", "not-an-email"
  end

  test "parameters in the wrong shape are refused without an error page" do
    post accounts_registration_path, params: { user: "x" }
    assert_response :bad_request
  end

  test "a logged-in user is sent away" do
    login(23)
    get new_accounts_registration_path
    assert_redirected_to root_path
    assert_no_difference("User.count") { sign_up }
    assert_redirected_to root_path
  end
end
