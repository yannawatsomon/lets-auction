# The mock identity page (docs/specs/2026-11-29-rights-and-item-review-design.md): who reaches
# it, what it stores and what a request can't change.
require "test_helper"

class Accounts::IdentityTest < ActionDispatch::IntegrationTest
  def newcomer
    @newcomer ||= User.create!(email: "new@example.test", display_name: "ผู้ใช้ใหม่", password: TEST_PASSWORD)
  end

  def save_identity(**attributes)
    patch accounts_identity_path, params: { identity: { full_name: "สมชาย ใจดี", phone: "0812345678" }.merge(attributes) }
  end

  test "a guest is sent to log in" do
    get accounts_identity_path
    assert_redirected_to new_accounts_session_path
    save_identity
    assert_redirected_to new_accounts_session_path
    get accounts_rights_path
    assert_redirected_to new_accounts_session_path
  end

  test "the page lives at /accounts/identity, in Thai" do
    assert_equal [ "/accounts/identity", "/accounts/rights" ], [ accounts_identity_path, accounts_rights_path ]
    sign_in_as newcomer
    get accounts_identity_path
    assert_response :success
    assert_select "html[lang=th]"
    assert_select "input[name=?]", "identity[full_name]"
    assert_select "input[name=?]", "identity[phone]"
    assert_no_match(/translation missing/i, response.body)
  end

  test "the form warns that this is a class demo" do
    sign_in_as newcomer
    get accounts_identity_path
    assert_select "body", /กรุณาใช้ชื่อและเบอร์สมมติ/
  end

  test "a user verifies and lands on their rights page" do
    sign_in_as newcomer
    get accounts_rights_path
    assert_select "body", /ยังไม่ได้ยืนยันตัวตน/
    assert_select "a[href=?]", accounts_identity_path

    save_identity
    assert_redirected_to accounts_rights_path
    follow_redirect!
    assert_select ".flash.notice", /ยืนยันตัวตนแล้ว/
    assert_select "body", /ยืนยันตัวตนแล้ว/
    assert_no_match(/ยังไม่ได้ยืนยันตัวตน/, response.body)
    assert newcomer.reload.identity_verified?

    get accounts_identity_path
    assert_select "input[name=?][value=?]", "identity[phone]", "0812345678"
    assert_select "input[name=?][value=?]", "identity[full_name]", "สมชาย ใจดี"
  end

  test "invalid input shows Thai errors with status 422" do
    sign_in_as newcomer
    save_identity(full_name: "", phone: "123")
    assert_response :unprocessable_content
    errors = css_select(".accounts-errors").text
    assert_includes errors, "ชื่อ-นามสกุล"
    assert_includes errors, "เบอร์มือถือ"
    assert_no_match(/translation missing/i, response.body)
    # What was typed stays in the form.
    assert_select "input[name=?][value=?]", "identity[phone]", "123"
    assert_not newcomer.reload.identity_verified?
  end

  test "an array or a hash where text is expected never errors" do
    sign_in_as newcomer
    [ { full_name: [ "ก" ] }, { phone: { x: "1" } } ].each do |bad|
      save_identity(**bad)
      assert_includes [ 400, 422 ], response.status, bad.inspect
    end
    patch accounts_identity_path, params: { identity: "ก" }
    assert_equal 400, response.status
    assert_not newcomer.reload.identity_verified?
  end

  test "forged fields are ignored" do
    sign_in_as newcomer
    save_identity(identity_verified_at: "2001-01-01", admin: "1", bidding_right_at: Time.current.to_s, id: "21")
    account = newcomer.reload
    assert_equal [ false, false ], [ account.admin?, account.bidding_right? ]
    assert_operator account.identity_verified_at, :>, 1.minute.ago
    assert_equal "ผู้ซื้อ B-04", user(21).display_name
    assert_not_equal "สมชาย ใจดี", user(21).full_name
  end

  test "an admin sees a notice and cannot save" do
    login 1
    get accounts_identity_path
    assert_response :success
    assert_select "body", /บัญชีแอดมินไม่ต้องยืนยันตัวตน/
    assert_select "input[name=?]", "identity[full_name]", count: 0
    save_identity
    assert_response :not_found
    assert_not user(1).identity_verified?
    get accounts_rights_path
    assert_select "body", /บัญชีแอดมินไม่มีสิทธิ์ประมูลหรือสิทธิ์ขาย/
  end

  test "the header links to the rights page for users and to the admin pages for admins" do
    sign_in_as newcomer
    get accounts_rights_path
    assert_select ".accounts-nav a[href=?]", accounts_rights_path, "สิทธิ์ของฉัน"
    assert_select ".accounts-nav a[href=?]", admin_bidding_auctions_path, count: 0

    login 1
    get accounts_rights_path
    assert_select ".accounts-nav a[href=?]", admin_bidding_auctions_path, "หน้าแอดมิน"
    assert_select ".accounts-nav a[href=?]", accounts_rights_path, count: 0
  end

  test "the sign-up page shows no account links" do
    get new_accounts_registration_path
    assert_select ".accounts-nav", count: 0
  end

  test "the old onboarding address is gone" do
    sign_in_as newcomer
    get "/user-onboarding"
    assert_response :not_found
    get "/user-onboarding/identity/edit"
    assert_response :not_found
  end

  test "name and phone are filtered from logs" do
    filter = ActiveSupport::ParameterFilter.new(Rails.application.config.filter_parameters)
    shown = filter.filter("identity" => { "full_name" => "สมชาย", "phone" => "0812345678" })
    assert_equal({ "full_name" => "[FILTERED]", "phone" => "[FILTERED]" }, shown["identity"])
  end
end
