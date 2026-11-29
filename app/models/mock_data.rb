# MOCK DATA: read-only stand-ins for `items` until product onboarding lands. Bidding reaches
# them through AuctionItems. People are real `users` rows. See ai/knowledge/mock-data.md.
#
# Rules: `available?` gates every mock store whose records point at a user id. Real accounts get
#   ids from 1, the ids those records use, so production loads none of them.
module MockData
  Item = Data.define(:id, :seller_id, :category, :title, :min_price_cents, :status) do
    def approved? = status == "approved"
    def seller = User.find_by(id: seller_id)
  end

  class << self
    # Development and test only. The other stores ask this before loading their seed.
    def available? = Rails.env.local?

    def items = available? ? (@items ||= load("items", Item)) : []

    def item(id) = items.find { |i| i.id == id.to_i }
    def approved_items = items.select(&:approved?)

    private

    def load(name, klass)
      rows = YAML.load_file(Rails.root.join("db/mock/#{name}.yml"))
      rows.map { |row| klass.new(**row.transform_keys(&:to_sym)) }.freeze
    end
  end
end
