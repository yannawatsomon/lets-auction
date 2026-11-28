---
name: code-comments
description: Use when writing, changing, refactoring or reviewing code in lets-auction (Ruby, ERB views, JavaScript, CSS, config, migrations, tests), so the next person or AI agent can continue without rescanning the codebase.
---

# Code comments

A comment lets the next reader act without opening five other files: what this code is for, what
it connects to, and why it is this way. The code already says what it does.

Write comments in English (`AGENTS.md`).

## File header: every file you create or change

Put it above the class, module, controller or view. Use the slots that apply, in this order.
**Purpose is always required.**

| Slot | Answers | Include when |
|---|---|---|
| Purpose | What is this for? Add the decision file or issue number. | Always |
| Connects | Who calls it, and what does it call or read? | It crosses files or modules |
| Rules | Which business rules does it enforce? | It enforces any |
| Mock | What is fake or temporary, and what replaces it? | It uses mock or in-memory data |

```ruby
# Where bidding gets its products (docs/decision/bidding.md, #28).
#
# Connects: reads ProductOnboarding::Store first (ids 201+), then bidding's YAML demo items.
#   Used by the admin auction pages, AuctionLot#item and the bidding services.
# Rules: bidding offers only approved items. Scheduling an auction moves a store item to
#   in_auction; cancel or unsold moves it back; a sale marks it sold.
# Mock: in memory, lost on restart. Replace with Item queries (ai/knowledge/mock-data.md).
class AuctionItems
```

A short file needs only the purpose line.

## Methods and lines

Comment a method when any of these is true:

- it enforces a business, money or permission rule
- it writes data, sends or broadcasts something, or enqueues a job
- it depends on call order, a lock or a transaction
- its result or failure would surprise a caller

Inside a method, comment the reason for a choice a reader might "fix" by mistake:

```ruby
# Compare-and-set on bid_count: SQLite ignores row locks, so this is what stops two winners.
```

## Syntax by file type

| File | Comment form |
|---|---|
| Ruby, YAML, shell | `# ...` |
| ERB view | `<%# ... %>` (not `<!-- -->`, which reaches the browser) |
| JavaScript | `// ...` |
| CSS | `/* ... */` |
| Migration | `#` above the class: why the change, and what existing data it affects |
| Test | `#` above the file or group: which rule or issue it protects |

## When you change code

Update the comments the change touches in the same edit, including the header's Connects, Rules
and Mock slots. A wrong comment is worse than none: delete one you can't make true.

A change other people need to know after pulling also gets an entry in
`ai/context/changelog.md`.

## Leave out

- Narration of the code (`# loop over lots`, `# set the name`)
- Change history, dates, "added by AI": git already records them
- Commented-out code
- A `TODO` without what is missing and which issue tracks it
- Secrets or personal data: this repo is public
- Generated or vendored files (`db/schema.rb`, `vendor/`, `bin/` binstubs)

## Older files

Add a header to a file you are already changing. Don't start a repository-wide comment pass
unless the user asks for one.

## Before you finish

For each file in your diff: does it have a purpose line, and does every comment near your change
still match the code?
