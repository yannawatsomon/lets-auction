require "test_helper"

# Step 1 pages (#17). Sample buyer 26 hasn't started, buyer 21 is completed (grade A).
class Onboarding::IdentityTest < ActionDispatch::IntegrationTest
  ADMIN = 1
  SELLER = 11
  COMPLETED_BUYER = 21
  FRESH_BUYER = 26
  NEW_ID = "1100000000075"

  setup do
    OnboardingStore.reset!
    Onboarding::IdentitiesController::RATE_LIMIT_STORE.clear
  end

  def submit(national_id: NEW_ID, phone: "0812345678", consent: "1")
    patch onboarding_identity_path, params: { identity: { national_id:, phone:, consent: } }
  end

  test "pages live under /user-onboarding, apart from /product-onboarding" do
    assert_equal "/user-onboarding", onboarding_path
    assert_equal "/user-onboarding/identity/edit", edit_onboarding_identity_path
    assert_equal "/user-onboarding/identity", onboarding_identity_path
  end

  test "guests are sent to login, admins get 404, any other signed-in user is let in" do
    get edit_onboarding_identity_path
    assert_redirected_to new_accounts_session_path

    login(ADMIN)
    get edit_onboarding_identity_path
    assert_response :not_found
    submit
    assert_response :not_found
    assert_equal "not_started", OnboardingStore.find(ADMIN).status

    login(SELLER) # holds no bidding right
    get edit_onboarding_identity_path
    assert_response :success
  end

  # These pages keep a national ID in unencrypted process memory, so the live site has none.
  test "the live site answers 404, even to a user with the bidding right" do
    Rails.application.reload_routes_unless_loaded # routes load lazily; draw them in the test env first
    original = Rails.env
    login(FRESH_BUYER)
    Rails.env = "production"
    get edit_onboarding_identity_path
    assert_response :not_found
    submit
    assert_response :not_found
    assert_equal "not_started", OnboardingStore.find(FRESH_BUYER).status
  ensure
    Rails.env = original
  end

  test "a new buyer fills step 1 and lands on the onboarding page" do
    login(FRESH_BUYER)
    get edit_onboarding_identity_path
    assert_response :success
    assert_select "input[type=checkbox][name='identity[consent]']"

    submit
    assert_redirected_to onboarding_path
    onboarding = OnboardingStore.find(FRESH_BUYER)
    assert_equal NEW_ID, onboarding.national_id
    assert_equal "identity_done", onboarding.status

    follow_redirect!
    assert_response :success
    assert_includes response.body, "X-XXXX-XXXX0-07-5"
    assert_not_includes response.body, NEW_ID
  end

  test "invalid answers re-render the form with errors and never echo the typed ID" do
    login(FRESH_BUYER)
    submit(national_id: "1100000000076", consent: "0")

    assert_response :unprocessable_content
    assert_select ".field-error", minimum: 2
    assert_not_includes response.body, "1100000000076"
    assert_equal "not_started", OnboardingStore.find(FRESH_BUYER).status
  end

  test "a national ID used by another account is refused" do
    login(FRESH_BUYER)
    submit(national_id: OnboardingStore.find(COMPLETED_BUYER).national_id)

    assert_response :unprocessable_content
    assert_includes response.body, "บัญชีอื่น"
  end

  test "step 1 submits are limited to 10 an hour per buyer, so IDs can't be probed" do
    login(FRESH_BUYER)
    10.times { submit(national_id: "1100000000076") }
    assert_response :unprocessable_content

    submit
    assert_response :too_many_requests
    assert_equal "not_started", OnboardingStore.find(FRESH_BUYER).status
  end

  test "a malformed identity param is a 400, not a crash" do
    login(FRESH_BUYER)
    patch onboarding_identity_path, params: { identity: "1100000000075" }

    assert_response :bad_request
  end

  test "a completed buyer sees only the masked ID and can still change the phone" do
    login(COMPLETED_BUYER)
    raw = OnboardingStore.find(COMPLETED_BUYER).national_id

    get edit_onboarding_identity_path
    assert_response :success
    assert_not_includes response.body, raw
    assert_includes response.body, ThaiNationalId.mask(raw)
    assert_select "input[name='identity[national_id]']", 0

    submit(national_id: nil, phone: "0899999999", consent: nil)
    assert_redirected_to onboarding_path
    assert_equal "+66899999999", OnboardingStore.find(COMPLETED_BUYER).phone
    assert_equal "completed", OnboardingStore.find(COMPLETED_BUYER).status
  end
end
