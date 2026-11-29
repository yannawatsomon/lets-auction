# lets-auction

> An auction website: anyone browses, verified users bid, admins run the auctions.
> Direction: [`ai/context/project.md`](ai/context/project.md) (Thai).

Ruby on Rails app, deployed to Railway from `main`. Continues the earlier `we-auction` repo.

## Status

Live at <https://lets-auction-production.up.railway.app/>. Accounts, selling, auctions, bidding,
results and the catalog run on real data; identity checks and payment are mock. What is done and
what is next: [`AGENTS.md`](AGENTS.md).

## Run it

Ruby version is in `.ruby-version`. On Windows use WSL, with the checkout in the WSL filesystem.

The app needs PostgreSQL. Before the first run, copy `.env.example` to `.env` and put in your own
development and test database URLs; [`ai/knowledge/database.md`](ai/knowledge/database.md) says
where they can come from.

```bash
cp .env.example .env   # once, then edit it
bin/setup      # installs gems, prepares the database, starts the server
bin/rails db:seed   # sample accounts to log in with (ai/knowledge/accounts.md)
bin/dev        # start the server later
bin/rails db:test:prepare test   # tests (what CI runs)
bin/rubocop && bin/brakeman      # lint and security scan
```

Open http://localhost:3000. **Merging to `main` deploys to production on Railway.**

## For collaborators

1. Read [`CONTRIBUTING.md`](CONTRIBUTING.md).
2. Read the decision log: [`docs/decision/README.md`](docs/decision/README.md).
3. New here, or using an AI agent? Start at [`AGENTS.md`](AGENTS.md). Shared knowledge and
   context live in [`ai/`](ai/README.md).

## Repo map

```
AGENTS.md          start here: state, how modules connect, rules
CLAUDE.md          Claude Code (imports AGENTS.md)
ai/                shared context, knowledge, playbooks
docs/decision/     decision log (what + why)
.claude/           shared Claude Code permissions + skills (code comments; 2 optional)
.github/           CI, PR/issue templates, Dependabot, Copilot pointer
app/ config/ db/ test/   the Rails app
```
