# lets-auction

> An auction website: anyone browses, verified users bid, admins run the auctions.
> Direction: [`ai/context/project.md`](ai/context/project.md) (Thai).

Ruby on Rails app, deployed to Railway from `main`. Continues the earlier `we-auction` repo.

## Status

Early; most features run on mock data. The foundation is being reworked (2026-11-28): see
[`ai/context/changelog.md`](ai/context/changelog.md) and
[`docs/decision/`](docs/decision/README.md).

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
3. Using an AI agent? It should start at [`AGENTS.md`](AGENTS.md) (a few hard rules only).
   Shared knowledge and context live in [`ai/`](ai/README.md).

## Repo map

```
AGENTS.md          entry point for all AI agents
CLAUDE.md          Claude Code (imports AGENTS.md)
ai/                shared context, knowledge, playbooks
docs/decision/     decision log (what + why)
.claude/           shared Claude Code permissions + skills (code comments; 2 optional)
.github/           CI, PR/issue templates, Dependabot, Copilot pointer
app/ config/ db/ test/   the Rails app
```
