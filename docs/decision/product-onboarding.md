# Product onboarding (seller lists a product, admin verifies it)

> **Partly superseded (2026-11-29):** items are a database table with one form at `/selling` and
> an admin review at `/admin/selling/items`; there are no files yet. The code names and mock data
> below no longer exist. How it works now: `ai/knowledge/selling.md`.

**Status:** Decided (2026-11-25) · **Effort:** M · **Deadline risk:** High — issues #48 to #54
of the `product onboarding` milestone build on these answers

## Context

A seller lists a product and an admin verifies it before it can go into an auction. The flow is
described in `product-onboarding-flow.md` (removed 2026-11-30, in git history)
(draft) and builds on [`scope.md`](scope.md) and the Milestone 1 design draft
`milestone-1-api-and-database.md` (removed 2026-11-30, in git history).
The flow doc leaves ten questions open; this file answers them. Every bullet under
**Decisions** was confirmed as written by @guy127 on 2026-11-25 (issue #47), including the video
limit of 2 over the team's UI sketch (1). The limits and file rules are already in the mock code
on `main`: `ProductOnboarding::Item::MEDIA_LIMITS` (`app/models/product_onboarding/item.rb`) and
`ProductOnboarding::UploadPolicy::LIMITS` (`app/models/product_onboarding/upload_policy.rb`); the
remaining bullets describe the real implementation that replaces the mock (#48 to #54). Tracking
issue: #47. Implementation plan: `2026-11-11-product-onboarding.md` (removed 2026-11-30, in git history).

Not decided here (owned elsewhere): money as integer satang → `bidding.md`; auth and roles →
`auth.md`; database (Postgres vs SQLite) → `stack.md`, `deployment.md`; Rails views vs a separate
client → `stack.md`.

## Decisions

- **Media limits.** What: 1 to 5 images (required), 0 to 2 videos (optional), counted per item
  and enforced by the server in a transaction that locks the item row. Why: buyers and the
  admin always have something to look at; the 5-image cap is from the Milestone 1 draft.
  Trade-off: a seller with only a video or a document cannot list. Alternative rejected: 1
  video, as in the team's UI sketch for adding a lot; 2 lets a seller show a product from two
  angles at no extra rule. Source: `scope.md` (2026-11-11), flow doc.
- **File formats and sizes.** What: images JPEG, PNG or WebP up to 10 MB; videos MP4 up to
  200 MB; documents PDF, JPEG or PNG up to 20 MB. The server checks the declared type and size
  before issuing an upload URL and checks the stored file again after upload. No video
  duration cap in Milestone 1. Why: covers phone photos and clips; 200 MB matches the team's
  UI sketch. Trade-off: a long clip can still be large; no duration check. Alternative
  rejected: allowing SVG or HTML-capable types (script risk). Source: flow doc suggestion,
  2026-11-11.
- **Documents: at most 10 per item, none required at listing.** What: the item can carry up to
  10 verification documents. Whether a 20M THB English item must have one is checked when the
  admin adds the item to an English event (#28), not when the seller lists it. Why: an item is
  not tied to an auction type until it is put in a lot, so listing cannot know. Trade-off: the
  seller finds out late that a document is needed; the admin can use "request more evidence".
  Alternative rejected: asking the seller to pick an auction type up front. Source: this
  proposal, 2026-11-11.
- **Details are free text.** What: title, category, description, minimum price and an optional
  contact channel; the form shows prompts (condition, size, age, defects, provenance) but
  stores them in the description. No new `items` columns. Why: structured fields are easy to
  add later and hard to remove. Trade-off: no filtering by brand, year or condition in the
  catalog. Alternative rejected: structured fields now (the team's UI sketch has brand,
  model, serial and year; revisit if the catalog needs filters). Source: flow doc, 2026-11-11.
- **No `draft` status.** What: submitting creates the item in `pending_review`; the wizard keeps
  its state in the browser until then. The state machine does not change. Why: fewer states
  for every query and screen. Trade-off: a seller who leaves loses unsent text, and uploaded
  files become orphans (next bullet). Alternative rejected: a `draft` status with autosave.
  Source: flow doc, 2026-11-11.
- **Orphaned uploads are purged after 48 hours.** What: a Solid Queue recurring job deletes
  unattached stored files older than 48 hours. Why: stops storage filling with abandoned
  uploads. Trade-off: a seller who comes back after two days re-uploads. Alternative
  rejected: a manual clean-up. Source: issue #49, 2026-11-11.
- **Superseded (2026-11-29):** items are a table now, see *Decisions — items in the database*.
  ~~**Product data runs on mock data until the structure between milestones is agreed.**~~ What:
  `ProductOnboarding::Item`, `Review` and `Store` are plain Ruby objects seeded from
  `db/mock/product_items.yml`, with no migrations and no `db/schema.rb` change, following the
  `MockData` pattern already on `main` (`mock-data.md` (removed 2026-11-30, in git history)). Public methods mirror
  what the real model will offer, so an ActiveRecord model can replace them in one place. Why:
  several milestones are building at once and each schema change conflicts with the others
  (`db/schema.rb`), while the users, auth and database decisions are still open. Trade-off:
  nothing is saved between restarts, row locks and database constraints are not exercised, and
  the swap to real tables is still to do. Alternative rejected: migrations now (a stub `users`
  table and Active Storage tables on this branch conflicted with other milestones' schema
  changes). Source: requested by yannawatsomon, 2026-11-11. The bullets below describe the real
  implementation that replaces the mock.
- ~~**The mock product-onboarding pages can be switched on in production with an env var.**~~
  **Superseded (2026-11-29):** real accounts replaced the mock login and the pages are
  development and test only, see `auth.md`.
  What: when the Railway variable `MOCK_PRODUCT_ONBOARDING=true` is set, `/product-onboarding`
  is served in production and the mock login is drawn there, **offering sellers only**. Without
  the variable production behaves as before (404). Admin and buyer mock users are never
  accepted in production, so every admin page still answers 404 and no real data is reachable;
  the product data and uploads are the in-memory mocks above. Why: the team wants to show the
  mock wizard on the Railway URL before real auth and storage exist. Trade-off: anyone who finds
  the URL can sign in as a fake seller and submit mock products (in memory, lost on restart or
  redeploy, no real files stored, no rate limit); turn the variable off once real auth lands.
  Alternative rejected: reusing the full mock login in production (it would let anyone open the
  admin pages and write real auction rows). Supersedes the "do not add an env-var switch" note
  in `mock-data.md` (removed 2026-11-30, in git history) for this one flag. Source: requested by yannawatsomon in chat,
  2026-11-11.
- **Files go through Rails' built-in Active Storage with direct upload.** What: `POST
  /uploads` validates kind, type and size, then returns a signed upload URL; the item stores an
  attachment, not a raw URL (`item_media` has a file attachment instead of a `url` column).
  Why: the framework already provides signed URLs and cleanup helpers, and the repo already has
  `image_processing`. Trade-off: differs from the design draft's `url` column. The production
  storage service (an S3-compatible bucket) is still undecided, and adding its gem needs
  approval. Alternative rejected: hand-rolled presigned URLs. Source: this proposal,
  2026-11-11.
- **Edits during review are caught, not blocked.** What: the admin's decision form carries the
  item's `lock_version`; if the seller changed the item since the admin opened it, the
  decision is refused and the admin sees the updated item. An item no longer in
  `pending_review` also refuses the decision. Why: no lock to release when an admin walks
  away. Trade-off: an admin occasionally reloads and re-reads. Alternative rejected: locking
  the item while the admin has it open. Source: this proposal, 2026-11-11.
- **A note is required for `reject` and `request_info`.** What: the review note cannot be
  blank for those two actions. Why: the seller must know why or what is missing. Trade-off:
  one more field for the admin. Source: flow doc proposal, 2026-11-11.
- **Every status change notifies the seller.** *(Waiting since 2026-11-29, see the review
  decisions below.)* What: a notification row is created in the same
  transaction as the review; the seller reads it at `GET /me/notifications`. Source: flow doc
  proposal, issue #53.
- **Any admin may verify any item.** What: no per-item reviewer assignment in Milestone 1.
  Why: `item_reviews.admin_id` supports assignment later. Source: flow doc, 2026-11-11.
- **No "copy from a rejected item" in Milestone 1.** What: after `reject` the seller creates a
  new item from scratch. Trade-off: re-uploading. Alternative rejected: a copy feature (extra
  scope). Source: flow doc question 9, 2026-11-11.

## Decisions — items in the database (confirmed 2026-11-29)

All approved by yannawatsomon with the PR 4 plan in chat, 2026-11-29.

- **Items are rows in `items`; the module is `selling` at `/selling`.** What: seller, title,
  description, category, optional contact channel, minimum price in satang, status. Why: every
  module needs the same, lasting items. Trade-off: no review history yet. Alternative rejected:
  keeping the in-memory store until files exist.
- **Review history waits for the review pages (foundation step 3).** What: no `item_reviews`
  table; an admin changes the status in the console. The rule above that reject and
  request-info need a note returns with those pages. Why: nothing would write the table.
  Trade-off: a seller learns no reason from the site. Alternative rejected: a table now.
- **The contact channel is stored, optional.** What: only the owner and the console see it, and
  it is filtered from logs. Why: the decided listing form has it. Trade-off: more personal data
  to look after. Alternative rejected: dropping the field.
- **Categories are a fixed list** (`Item::CATEGORIES`). Why: the catalog can filter on them.
  Trade-off: adding one needs a code change. Alternative rejected: free text.
- **Removing a selling right** stops new, edit, resubmit and withdraw, takes the person's
  approved items off the admin's list and blocks scheduling a draft that holds them; auctions
  already scheduled go on. Why: removing a right should take effect. Trade-off: the person
  can't withdraw their own item any more. Alternative rejected: leaving the items auctionable.
- **One form, no files.** What: the wizard and upload pages are gone; the media limits above
  are kept in `Selling::UploadPolicy` and apply again when files return (step 3). Why: storage
  is not chosen. Trade-off: items have no pictures. Alternative rejected: deleting the rules.
- **Development databases that held demo auctions are reset.** What: `bin/rails db:reset`. Why:
  their lots point at mock item ids. Trade-off: development data is lost. Alternative rejected:
  a migration that deletes demo lots (bids are append-only).

## Decisions — review in the admin pages (confirmed 2026-11-29)

From the design approved by yannawatsomon in chat, 2026-11-29
(`2026-11-29-rights-and-item-review-design.md` (removed 2026-11-30, in git history)).

- **Items are reviewed at `/admin/selling/items`, and each decision is kept.** What: approve,
  reject or request information, with a note for the last two, in `item_reviews`; a decision from
  a page opened before the item changed is refused. This brings back the review history that
  waited for these pages. Why: the rules above, without the console. Trade-off: no per-item
  assignment. Alternative rejected: console review.
- **Notifications on status changes wait.** What: the seller sees the status and the latest note
  on `/selling`; no notification is created, which sets aside "Every status change notifies the
  seller" above for now. Why: the simplest flow that works comes first. Trade-off: the seller has
  to look. Alternative rejected: a notifications table and page now.

## Rules / examples

| Kind | Min | Max | Types | Size limit |
| --- | --- | --- | --- | --- |
| image | 1 | 5 | JPEG, PNG, WebP | 10 MB |
| video | 0 | 2 | MP4 | 200 MB |
| document | 0 | 10 | PDF, JPEG, PNG | 20 MB |

## Open questions

- ~~**Who confirms these proposals?**~~ Confirmed by @guy127, 2026-11-25 (#47).
- ~~**Video count:** 2 here, 1 in the team's UI sketch. Which one?~~ 2, confirmed by @guy127,
  2026-11-25.
- **Production file storage:** which S3-compatible service, and who approves the gem? Blocks
  the production half of #49.
- ~~**Database:** the row-lock rule cannot be tested on SQLite.~~ PostgreSQL since 2026-11-28 →
  `stack.md`.
- **Users and auth** do not exist on `main` yet → `auth.md`, user-onboarding milestone (#16).
  Blocks #48 onward.
- **Language of the design docs** (Thai vs English) → `README.md` open questions.
