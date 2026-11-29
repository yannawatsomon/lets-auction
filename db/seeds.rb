# Data a new database needs, loaded by bin/rails db:seed and by db:prepare on a database it
# creates. Safe to repeat.
#
# Connects: Accounts::SampleUsers (db/sample_users.yml), then Selling::SampleItems
#   (db/sample_items.yml), whose sellers are those accounts.
# Rules: only sample data for development and test. Nothing here runs against production: the first
#   admin there is made by hand (ai/knowledge/accounts.md).
Accounts::SampleUsers.seed!(password: ENV["SAMPLE_USER_PASSWORD"].presence)
Selling::SampleItems.seed!
