# Catalog Shows Real Auctions (pull request C) Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:executing-plans to implement this plan task-by-task.

**Goal:** The home page and `/catalog` show the lots of real auctions, and a card opens a page that describes the item.

**Spec:** step 4 of the order of work in [`ai/context/project.md`](../../ai/context/project.md): "the catalog shows real rounds, an item detail page, the auction room". The auction room exists.

## Design

- The catalog reads its lots through one seam, `Catalog::Inventory.call(viewer:, now:)`, which asks `Bidding::CatalogFeed` (built for this swap). Filters, sections, highlights and load more stay as they are.
- A card links to the bid room page of its lot (`/bidding/lots/:id`), which gains the item's description. Guests can read it; bidding there still needs a login and the right.
- The sample inventory leaves the app. The catalog's tests keep using it, from `test/support/`, so every tested behaviour stays tested.

| Choice | Options | Picked |
|---|---|---|
| Item detail page | The lot page plus a description / a new catalog page | The lot page: one page per lot, already visible by the same rules |
| Sample listings | Remove / show while no auction exists | Remove: a visitor must not read invented lots as auctions |

## Global Constraints

- Anti-goals: showing anything about bids (amounts, counts, bidders); showing a draft or cancelled auction, or an English lot to someone not invited; showing a seller's contact channel; losing a tested catalog behaviour.
- Thai pages. Files in English except `ai/context/{project,changelog,glossary}.md`. Comments follow `.claude/skills/code-comments`.
- No new gems, no Railway changes. Branch `yannawatsomon-feat-catalog-real-auctions`. Full suite: `bin/rails db:test:prepare test` in WSL.

## Decisions (the lead asked on 2026-11-29 to proceed without waiting for approval)

1. The sample listings are removed from the site; it is empty until an admin schedules an auction. `CATALOG_DEMO` no longer does anything.
2. A card opens the lot page.
3. The catalog takes the newest 500 lots.

## Review Focus

1. A guest, an uninvited and a revoked bidder never see an English lot in the catalog; nobody sees a draft or a cancelled auction (Task 1).
2. The catalog and the lot page never carry bid amounts, counts, bidders or the contact channel (Tasks 1 and 2).
3. An empty database: the home page and `/catalog` render, with no error and no sample banner (Task 1).
4. Many lots don't cost one item query each (Task 1).
5. Item text with markup or very long words is shown as text and doesn't break the page (Task 2).

---

### Task 1: the catalog reads real auctions

**Files:** create `app/services/catalog/inventory.rb`, `test/support/catalog_demo_lots.rb`, `test/integration/catalog_inventory_test.rb`; modify `app/controllers/concerns/catalog_page.rb`, `app/views/catalog/{_page,_highlights,_card}.html.erb`, `app/services/bidding/catalog_feed.rb`, `app/models/auction_items.rb`, `test/test_helper.rb`, the `test/controllers/catalog_*` and `home_controller_test.rb`, `test/services/bidding/catalog_feed_test.rb`; delete `app/services/catalog/demo_lots.rb`, `config/initializers/catalog_demo.rb`, `test/services/catalog/demo_lots_test.rb`, and the sample camera image if nothing else uses it.

- [ ] Write the failing tests: a scheduled lot appears on `/` and `/catalog` with a link to its lot page; drafts, cancelled and uninvited English lots don't; an invited bidder sees theirs; an empty database renders; no sample banner; the feed loads items in one query and links to the lot.
- [ ] Run them: FAIL.
- [ ] Implement; move the sample inventory to `test/support/` and have the catalog tests stub the seam with it.
- [ ] Full suite PASS. Commit `feat: show real auctions in the catalog`.

### Task 2: the lot page describes the item

**Files:** modify `app/views/bidding/lots/show.html.erb`, `app/assets/stylesheets/bidding.css`; test `test/integration/bidding_lot_page_test.rb`.

- [ ] Failing test: a guest reads the description as text (markup escaped, line breaks kept); never the contact channel or the seller's name.
- [ ] Implement; full suite PASS. Commit `feat: describe the item on the lot page`.

### Task 3: documents

**Files:** `ai/context/{changelog,project}.md`, `ai/knowledge/{catalog-sections,mock-data,module-map,bidding-conventions}.md`, `docs/decision/{product-catalog,deployment,README}.md`

- [ ] Record the swap; supersede, never delete, the sample-listing decisions. Check links and that no page says the catalog shows samples. Commit `docs: record the catalog on real auctions`.

## After merging

The deploy ran; `/up`, `/`, `/catalog` and `/bidding/auctions` answer 200; the home page shows no sample banner.
