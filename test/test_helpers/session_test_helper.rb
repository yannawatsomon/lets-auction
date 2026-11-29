# Logs integration tests in and out without going through the login page: it makes the Session row
# and the signed cookie a real login would (Accounts::Authentication).
module SessionTestHelper
  def sign_in_as(user)
    session = user.sessions.create!
    jar = ActionDispatch::TestRequest.create.cookie_jar
    jar.signed[:session_id] = session.id
    cookies["session_id"] = jar[:session_id]
    session
  end

  def sign_out = cookies.delete("session_id")

  # Log in as the sample account with this id (db/sample_users.yml).
  def login(id) = sign_in_as(User.find(id))
end

ActiveSupport.on_load(:action_dispatch_integration_test) do
  include SessionTestHelper

  # The limit counters live in the process, so attempts would pile up from test to test.
  setup { Accounts::BaseController::RATE_LIMIT_STORE.clear }
end
