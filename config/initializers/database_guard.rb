# Runs the database guard while Rails starts, so the app and every database command (db:drop,
# db:create, tests) are checked before anything connects. Rules: config/database_guard.rb.
require Rails.root.join("config/database_guard").to_s

DatabaseGuard.check!(env_name: Rails.env.to_s, env: ENV)
