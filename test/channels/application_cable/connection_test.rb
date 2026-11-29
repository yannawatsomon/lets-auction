# Who a WebSocket belongs to (app/channels/application_cable/connection.rb): only the holder of a
# signed cookie for a live session is identified.
require "test_helper"

class ApplicationCable::ConnectionTest < ActionCable::Connection::TestCase
  test "no session means an anonymous connection" do
    connect
    assert_nil connection.current_user
  end

  test "a signed session cookie identifies the user" do
    cookies.signed[:session_id] = user(21).sessions.create!.id
    connect
    assert_equal user(21), connection.current_user
  end

  test "an unsigned cookie is anonymous" do
    cookies[:session_id] = user(21).sessions.create!.id.to_s
    connect
    assert_nil connection.current_user
  end

  test "an expired session is anonymous" do
    session = user(21).sessions.create!
    session.update_columns(created_at: Session::LIFETIME.ago - 1.second)
    cookies.signed[:session_id] = session.id
    connect
    assert_nil connection.current_user
  end
end
