# AI agent hub

**Status:** Decided · **Effort:** S · **Deadline risk:** Low

## Context

Collaborators use Claude Code and possibly other agents. They share project knowledge and a few
hard rules, but each person already has their own agent rules, skills and habits that suit them.

## Decisions

- **`AGENTS.md` is the single vendor-neutral entry point, and it holds hard rules only.** What:
  `CLAUDE.md` imports it with `@AGENTS.md`; Copilot and Cursor files only point to it. It lists
  the few rules that protect shared, hard-to-undo things (`agent-boundaries.md`) plus project
  facts; it does not prescribe a workflow. Why: unknown agent mix; one file to maintain; extra
  mandatory process slowed other people's agents. Alternative rejected: separate full rule files
  per tool (they drift apart). Source: user, 2026-11-10; narrowed by user, 2026-11-11.
  **Changed (2026-11-28):** it also tells agents what to read first, see the last bullet.
- **Shared knowledge lives in `ai/`; decisions in `docs/decision/`. Both are reference, not
  mandatory reading.** **Changed (2026-11-28):** two files are now read first, see the last
  bullet. What: `ai/context`, `ai/knowledge`, `ai/playbooks`. Why: one
  discoverable place, reviewed via PRs. Trade-off: needs discipline to keep current. Alternative
  rejected: wiki (not versioned with code, not visible to agents). Source: user, 2026-11-10.
- ~~**Only two own skills ship in `.claude/skills/`: `security-review` and `record-decision`.**~~
  **Superseded in part (2026-11-28):** `code-comments` is a third own skill, see the last bullet.
  No third-party skills are vendored, and these two stay optional. Original: What: both optional. No third-party skills are vendored (the 15 copies of `obra/superpowers`
  and `mattpocock/skills`, `THIRD_PARTY.md` and `licenses/` were removed 2026-11-11), and
  `decision-first` and `update-ai-hub` were dropped. Why: collaborators install the skills they
  like; committed copies forced one workflow on everyone, duplicated plugins people already had
  and added about 3,000 lines. Trade-off: no shared skill set; the path stays Claude-named.
  Alternative rejected: keeping the vendored set as optional (still loaded and listed in every
  agent's context). Source: user, 2026-11-11 (supersedes the 2026-11-10 decision to commit
  third-party skills).
- **Agents read the direction page and the changelog first, both in Thai.** What: `AGENTS.md`
  requires `ai/context/project.md` and `ai/context/changelog.md` before planning, creating
  issues or editing code; a PR that changes the flow, rules or structure adds a changelog entry.
  These two files are in Thai, an exception to "files in English". This replaces "reference, not
  mandatory reading" for these two files only. Why: collaborators and their agents need to learn
  what changed when they pull, and the team reads Thai. Trade-off: two files to keep current,
  more for every agent to read, and no guarantee an agent follows it. Alternative rejected: notes
  kept outside the repo (not pulled) and relying on commit messages (agents don't read them
  unprompted). Source: yannawatsomon in chat, 2026-11-28.
- **Code carries comments, described in the `code-comments` skill, for every agent and
  person.** What: `.claude/skills/code-comments/SKILL.md` says what a file header and method
  comments contain; `AGENTS.md` points every agent to it. Comments are in English. Older files
  get a header when they are next changed. Why: whoever continues the work, including the same
  agent later, shouldn't have to rescan the codebase to learn what it does. Trade-off: more to
  write and keep true; a stale comment misleads; nothing checks it automatically. Alternative
  rejected: relying only on `ai/knowledge/` notes (further from the code, so they go stale
  unnoticed). Source: yannawatsomon in chat, 2026-11-28.

## Open questions

- Add a CI check that tool pointer files still reference `AGENTS.md`?
