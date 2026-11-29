# Right requests and item review: design

**Status:** approved by the project lead (yannawatsomon, in chat, 2026-11-29)

## Intent

lets-auction is coursework, and the aim now is a whole app that works from end to end. Rights and
item approval still need a person typing in the production console. This work moves both into the
web in their simplest form. Detail can be added later.

Builds on [`product-direction.md`](../decision/product-direction.md),
[`foundation design`](2026-11-28-foundation-design.md) and
[`product-onboarding.md`](../decision/product-onboarding.md).

## Goals

- A user passes a mock identity step, asks for the bidding or the selling right, and an admin
  approves or rejects it in the web.
- An admin reviews items in the web, and the seller sees the result and the reason.
- The old 4-step onboarding is gone.

## Non-goals

- Real identity checks (national ID, card photo, OTP), file uploads, notifications.
- Removing a right from the web (the console command stays).
- Catalog showing real auctions, item detail page, payment, landing page.

## Anti-goals

- A rule that holds today stops holding: who may bid or list, item status moves, the own-item
  block, a seller seeing only their own items.
- Pages that ask for sensitive data, or real personal data in this public repo.

## Constraints

- Merging to `main` deploys. No Railway setting changes.
- The pages are open on the live site, since they collect nothing sensitive. Each needs a login,
  and the admin pages refuse everyone else as the auction pages do.
- Thai pages with text in `config/locales/`; modules `accounts`, `selling`, `admin`
  ([`project-structure.md`](../decision/project-structure.md)). No new gems.

## Approaches

| Identity step | What the user and the admin do | Trade-off |
|---|---|---|
| **Passes at once (picked)** | Name and phone, verified on saving; the admin reviews right requests only | Nothing is checked about the person |
| One application | One form with details and the wanted right; one review | The identity step disappears from the flow |
| Two reviews | Identity is reviewed, then the right request | Closest to the earlier flow; two queues and two waits |

The lead picked the first in chat on 2026-11-29: the flow stays visible, and a real check can
later replace the first step alone.

Landing: two pull requests, following the small-pull-request rule, instead of one large one.

## Design

### Pull request A: identity and right requests

- `users` gains `full_name` (at most 100 characters), `phone` and `identity_verified_at`.
- `/accounts/identity`: full name and Thai mobile number (`ThaiPhoneNumber`). A notice says this
  is a class demo and asks for made-up details. Saving verifies at once; both fields can be
  edited later with no review. Both are filtered from logs.
- `/accounts/rights`, linked in the header: identity state and, for each right, held, waiting,
  rejected with its reason, or a request button.
- Table `right_requests`: user, right (`bidding` or `selling`), optional note of at most 1000
  characters (for bidding, what the user can show about assets), status (`pending`, `approved`,
  `rejected`), reason, deciding admin, decision time.
- A request needs a verified identity, a non-admin account and a right not yet held. One pending
  request per user and right, enforced by the database. After a rejection the user may ask again.
- `/admin/accounts/right_requests`: pending requests, oldest first, with name, email, phone and
  note. Approve, or reject with a required reason. The decision is made under a row lock, grants
  the right on approval and writes an audit row naming the admin. A request already decided is
  refused. Approving someone who already holds the right leaves the grant time alone.
- One shared admin layout with a menu (auctions, right requests); the auction pages move to it.
- Messages that say to contact an admin for a missing right link to `/accounts/rights`.
- Removed: `/user-onboarding`, its controllers, views, styles and tests, `UserOnboarding`,
  `OnboardingStore`, the score classes, `ThaiNationalId` and `db/mock/user_onboardings.yml`.
- Seeds: sample accounts that hold a right are verified; one sample request is waiting.
- Rights already granted stay, with or without a verified identity.

### Pull request B: item review

- `/admin/selling/items`: items waiting for review, oldest first, and a detail page with approve,
  reject and request more information. Reject and request need a note. Any admin may review.
- Table `item_reviews` (item, admin, action, note, time), never edited; each decision also writes
  an audit row.
- `items.lock_version`: the decision form carries it. A decision is refused when the seller
  changed the item since the page was opened, or the item is no longer `pending_review`.
- The seller sees the latest note on `/selling` and on the edit page, and resubmits as today.
- The contact channel stays hidden from admin pages (decided with the items table).
- The admin menu gains item review.

## Decisions this changes

Recorded in the pull request that makes each change:

- Asset evidence is not uploaded for now; a bidding request carries an optional note
  (`product-direction.md`).
- The 4-step onboarding and its score are removed (`user-onboarding.md`).
- Admins grant rights in the web; the console stays for removal (`auth.md`).
- Notifications on item status changes wait; the status shows on `/selling`
  (`product-onboarding.md`).

`ai/context/` (changelog, direction page, glossary) and `ai/knowledge/` follow. Issues #21 and
#66 no longer apply; the lead tells their owner.

## Done when

On a local server, with no console: sign up, verify identity, ask for the selling right, an admin
approves it, list an item, an admin approves it, and put it in an auction. A second account gets
the bidding right the same way and bids. Tests cover each refusal named above.

## Left to the builder

Page layout using today's styles, class names and indexes.

## Before a live demo (not part of this work)

Bidding on the live site still needs the three `ACTIVE_RECORD_ENCRYPTION_*` variables and
`SOLID_QUEUE_IN_PUMA=1` ([`deployment.md`](../decision/deployment.md)).
