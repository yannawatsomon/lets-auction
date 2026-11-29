# The sample accounts for development and test (db/sample_users.yml). Their ids are the ones the
# remaining mock data refers to, and production must never get them.
require "test_helper"

class Accounts::SampleUsersTest < ActiveSupport::TestCase
  IDS = [ 1, 2, 11, 12, 21, 22, 23, 24, 25, 26 ].freeze

  # The fixtures load the same people; their sample items must go first.
  setup do
    RightRequest.delete_all
    Item.delete_all
    User.delete_all
  end

  def seed! = Accounts::SampleUsers.seed!(password: TEST_PASSWORD)

  test "creates the sample ids with their rights and is safe to repeat" do
    2.times { seed! }
    assert_equal IDS, User.order(:id).pluck(:id)
    assert_equal [ 1, 2 ], User.where(admin: true).order(:id).pluck(:id)
    assert_equal [ 11, 12 ], User.where.not(selling_right_at: nil).order(:id).pluck(:id)
    assert_equal [ 21, 22, 23, 24, 25, 26 ], User.where.not(bidding_right_at: nil).order(:id).pluck(:id)
    assert User.find(21).authenticate(TEST_PASSWORD)
    holders = User.where.not(bidding_right_at: nil).or(User.where.not(selling_right_at: nil))
    assert holders.all?(&:identity_verified?), "every sample account with a right is verified"
    assert_not User.where(admin: true).any?(&:identity_verified?)
    assert_operator User.create!(email: "next@example.test", display_name: "ถัดไป", password: TEST_PASSWORD).id, :>, 26
  end

  test "leaves one bidding request waiting, from seller A" do
    2.times { seed! }
    assert_equal [ [ 11, "bidding", "pending" ] ], RightRequest.pluck(:user_id, :kind, :status)

    Accounts::RightRequests.reject!(RightRequest.sole.id, admin: User.find(1), reason: "ลอง")
    seed!
    assert_equal 1, RightRequest.count, "a decided sample request isn't asked again"
  end

  test "a given password replaces the old one; without one it stays" do
    seed!
    Accounts::SampleUsers.seed!(password: "#{TEST_PASSWORD}-2")
    assert User.find(21).authenticate("#{TEST_PASSWORD}-2")
    output, = capture_io { Accounts::SampleUsers.seed! }
    assert_equal "", output
    assert User.find(21).authenticate("#{TEST_PASSWORD}-2")
  end

  test "without a password it makes one up and prints it" do
    output, = capture_io { Accounts::SampleUsers.seed! }
    printed = output[/password: (\S+)/, 1]
    assert printed, output
    assert User.find(21).authenticate(printed)
  end

  test "does nothing in production" do
    original = Rails.env
    Rails.env = "production"
    seed!
    assert_equal [ 0, 0 ], [ User.count, RightRequest.count ]
  ensure
    Rails.env = original
  end

  test "leaves an id taken by someone else alone" do
    mine = User.create!(id: 21, email: "mine@example.test", display_name: "ของฉัน", password: TEST_PASSWORD)
    capture_io { seed! }
    assert_equal "mine@example.test", mine.reload.email
    assert_not mine.bidding_right?
    assert_equal IDS, User.order(:id).pluck(:id)
  end
end
