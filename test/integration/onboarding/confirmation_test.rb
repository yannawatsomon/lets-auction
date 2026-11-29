require "test_helper"

# Step 4 pages (#20). Buyer 26 hasn't started; 21 is completed (A); 25 is completed (E).
class Onboarding::ConfirmationTest < ActionDispatch::IntegrationTest
  SELLER = 11
  COMPLETED_A = 21
  COMPLETED_D = 24
  COMPLETED_E = 25
  FRESH_BUYER = 26

  setup do
    OnboardingStore.reset!
    Onboarding::IdentitiesController::RATE_LIMIT_STORE.clear
  end

  def score_with_income(baht)
    patch onboarding_identity_path, params: { identity: { national_id: "1100000000075", phone: "0812345678", consent: "1" } }
    patch onboarding_employment_path, params: { employment: {
      occupation: "private_employee", monthly_income: baht.to_s, years_experience_total: "6", years_in_current_job: "2" } }
    post onboarding_score_path
  end

  test "lives at /user-onboarding/confirmation" do
    assert_equal "/user-onboarding/confirmation", onboarding_confirmation_path
  end

  test "guests are sent to login; a user without the bidding right is let in" do
    get onboarding_confirmation_path
    assert_redirected_to new_accounts_session_path
    login(SELLER)
    post onboarding_confirmation_path, params: { confirmation: { declaration: "1" } }
    assert_redirected_to onboarding_score_path # the earlier steps first, as for anyone
  end

  test "a buyer who hasn't been scored is sent to step 3" do
    login(FRESH_BUYER)
    get onboarding_confirmation_path
    assert_redirected_to onboarding_score_path
  end

  test "a scored buyer sees the result, that it decides nothing, and a declaration box" do
    login(FRESH_BUYER)
    score_with_income(45_000) # 42 → D

    get onboarding_confirmation_path
    assert_response :success
    assert_select "ol.ob-steps > li[aria-current=step]", text: /ยืนยันผล/
    assert_select ".ob-score", text: /42/
    assert_select ".ob-access", text: /ยังไม่มีผลต่อสิทธิ์ประมูล/
    assert_select "input[type=checkbox][name='confirmation[declaration]']"
  end

  test "confirming without the declaration is refused" do
    login(FRESH_BUYER)
    score_with_income(45_000)

    post onboarding_confirmation_path, params: { confirmation: { declaration: "0" } }
    assert_response :unprocessable_content
    assert_select ".field-error"
    assert_equal "scored", OnboardingStore.find(FRESH_BUYER).status
  end

  test "confirming completes onboarding and shows the success page" do
    login(FRESH_BUYER)
    score_with_income(45_000)

    post onboarding_confirmation_path, params: { confirmation: { declaration: "1" } }
    assert_redirected_to onboarding_confirmation_path
    assert OnboardingStore.find(FRESH_BUYER).completed?

    follow_redirect!
    assert_select ".ob-done-panel h2", text: /ยืนยันเรียบร้อย/
    assert_select "a.btn.primary[href='#{root_path}']", text: /ไปดูสินค้า/
  end

  test "no grade says anything about who may bid" do
    [ COMPLETED_A, COMPLETED_D, COMPLETED_E ].each do |id|
      login(id)
      get onboarding_confirmation_path

      assert_select ".ob-access", text: /ยังไม่มีผลต่อสิทธิ์ประมูล/
      assert_select ".ob-access", text: /sealed|หลักฐานรายได้|ยังเข้าประมูลไม่ได้/, count: 0
      assert_select "a.btn[href=?]", onboarding_path, text: "ดูขั้นตอนทั้งหมด"
    end
  end

  test "the overview links step 4 once scored" do
    login(FRESH_BUYER)
    score_with_income(45_000)
    get onboarding_path

    assert_select "a.btn.primary[href='#{onboarding_confirmation_path}']"
  end
end
