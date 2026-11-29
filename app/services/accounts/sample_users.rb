# Creates the sample accounts in db/sample_users.yml for local use.
#
# Connects: db/seeds.rb calls it (bin/rails db:seed, and db:prepare on a new database).
# Rules: development and test only; production accounts are made by people (ai/knowledge/accounts.md).
#   Safe to repeat. It never takes over an account someone else made.
module Accounts
  module SampleUsers
    LIST = Rails.root.join("db/sample_users.yml")

    module_function

    # password: set on every sample account when given (SAMPLE_USER_PASSWORD). Without it, new
    # accounts get a random one, printed once, and existing ones keep theirs.
    def seed!(password: nil)
      return unless Rails.env.local?

      made_up = nil
      YAML.load_file(LIST).each do |row|
        user = User.find_by(id: row["id"])
        if (user && user.email != row["email"]) || (!user && User.exists?(email: row["email"]))
          warn "Sample user #{row["key"]} skipped: id #{row["id"]} or #{row["email"]} belongs to another account"
          next
        end

        user ||= User.new(id: row["id"], email: row["email"], password: password || (made_up ||= SecureRandom.base58(16)))
        # Setting the same password again would still end the account's sessions (User).
        user.password = password if password && !user.authenticate(password)
        user.assign_attributes(attributes_for(row, user))
        user.save!
      end
      puts "New sample accounts have the password: #{made_up}" if made_up
      # Explicit ids don't move the sequence; without this the next sign-up would reuse one.
      User.connection.reset_pk_sequence!(User.table_name)
      seed_waiting_request!
    end

    # One request waiting in a new database, so the admin queue has something to show: seller A
    # asks to bid. Not asked again once decided.
    def seed_waiting_request!
      row = YAML.load_file(LIST).find { |r| r["key"] == "seller_a" }
      seller = User.find_by(id: row["id"], email: row["email"])
      return unless seller&.identity_verified?
      return if seller.bidding_right? || seller.right_requests.exists?(kind: "bidding")

      RightRequests.submit!(user: seller, kind: "bidding", note: "คำขอตัวอย่างสำหรับลองหน้าแอดมิน")
    end

    def attributes_for(row, user)
      rights = {
        display_name: row["display_name"], admin: row["admin"],
        bidding_right_at: (user.bidding_right_at || Time.current if row["bidding_right"]),
        selling_right_at: (user.selling_right_at || Time.current if row["selling_right"])
      }
      identity = identity_for(row)
      return rights if identity.empty?

      rights.merge(full_name: user.full_name || identity[:full_name], phone: user.phone || identity[:phone],
        identity_verified_at: user.identity_verified_at || Time.current)
    end

    # The made-up identity of a sample account that holds a right (the test fixtures read it
    # too). Empty for the others, whose identity is left as it is.
    def identity_for(row)
      return {} unless row["bidding_right"] || row["selling_right"]

      { full_name: "ผู้ใช้ตัวอย่าง #{row["display_name"]}", phone: format("+668000000%02d", row["id"]) }
    end
  end
end
