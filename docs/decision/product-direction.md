# Product direction

**Status:** Decided (2026-11-28) · **Effort:** L · **Deadline risk:** Medium — no deadline, but the current code follows the older design

## Context

Each milestone was built separately on its own mock data, and the pieces don't form one path from
listing an item to paying for it. This file records the product-wide choices. The plain-language
version for the team is [`ai/context/project.md`](../../ai/context/project.md). It changes
earlier choices in [`user-onboarding.md`](user-onboarding.md), [`bidding.md`](bidding.md) and
[`scope.md`](scope.md). Since 2026-11-29 accounts, bidding and items follow them.

## Decisions

- **Guests browse; only users with the bidding right bid.** What: the catalog and item pages are
  open to everyone; a guest who tries to bid is sent to log in. Why: visitors can see what is on
  offer before signing up. Trade-off: item pages must never show anything a guest shouldn't see.
  Alternative rejected: none discussed. Source: yannawatsomon in chat, 2026-11-28.
- **One account can both bid and sell; admins have a separate account.** What: bidding and
  selling are rights added to one user account. Why: a user can ask to become a seller and
  verifies identity only once. Trade-off: needs the own-item rule below, and code that checks a
  single role must check the right instead. Alternative rejected: separate buyer and seller
  accounts (sign up and verify twice). Source: yannawatsomon in chat, 2026-11-28.
- **Bidding right: an admin checks proof of assets once; pass means the user may bid.**
  *(Partly superseded 2026-11-29: nothing is uploaded for now, see the class-demo decisions.)* What:
  after identity verification the user uploads evidence, an admin approves or rejects it, and
  there are no levels or limits. Invite-only auctions still need the admin to invite the user.
  Why: keep it simple for now. Trade-off: no automatic tier protects high-value lots; the admin's
  invitation is the only extra filter. Alternative rejected: credit grades A–E (the earlier
  design), a limit in baht, and new evidence for every auction (more admin work). Source:
  yannawatsomon in chat, 2026-11-28.
- **Selling right: verify identity, then an admin approves; no proof of buying power.** Why:
  selling doesn't need purchasing power. Trade-off: more steps before a first listing and more
  admin work. Alternative rejected: sellers skip verification (the earlier design). Source:
  yannawatsomon in chat, 2026-11-28.
- **Admins create and control every auction; sellers only submit items.** What: a seller sends
  an item with its certificates, an admin verifies it, and admins pick verified items into an
  auction and choose its format, rules and who may take part. Why: the platform runs the sales.
  Trade-off: sellers don't control when or how their item is sold. Alternative rejected: none
  discussed. Source: yannawatsomon in chat, 2026-11-28.
- **A seller can't join an auction that contains their own item.** What: keep the existing check
  on registration and invitation (`app/models/auction_participant.rb`) and on bidding. Why: the
  conflict of interest, now possible with one account. Trade-off: the seller is also shut out of
  the other lots in that auction. Alternative rejected: blocking only their own lot. Source:
  yannawatsomon in chat, 2026-11-28.
- **Build the real foundation before more features.** What: production database, real login,
  user and item tables first; then verification, item review, the catalog and auction room, and
  payment. Why: stop building on separate mock stores. Trade-off: visible progress is slower and
  the foundation blocks other work. Alternative rejected: connecting the whole path on mock data
  first. Source: yannawatsomon in chat, 2026-11-28.
- **The project lead (yannawatsomon) reworks the foundation first.** What: the lead builds the
  steps in `project.md` and records each change in `ai/context/changelog.md`. Why: one person
  keeps the pieces consistent. Trade-off: a single bottleneck. Alternative rejected: everyone
  continuing in parallel (how the pieces drifted apart). Source: yannawatsomon in chat,
  2026-11-28.

- **Rework inside this repository; old code gives way, tested rules carry over.** What: any
  existing code may be rewritten or removed. Rules and tests that still apply (concurrent bids,
  sealed secrecy, encrypted national IDs) move to the new code. Why: the modules don't fit
  together and would need changing anyway. Trade-off: old structure is carried until each part
  is rewritten. Alternative rejected: a new application from scratch (the same rules would be
  designed and tested again). Source: yannawatsomon in chat, 2026-11-28.
- **No deadline for now.** What: finish each step so it works before starting the next. Why: no
  date has been set. Trade-off: nothing forces a cut-line. Alternative rejected: none discussed.
  Source: yannawatsomon in chat, 2026-11-28.
- **The web interface is in Thai.** What: user-facing text lives in `config/locales/` so English
  can be added later; short English headings are fine as decoration. Why: the existing pages and
  the audience are mostly Thai. Trade-off: English needs a translation pass later. Alternative
  rejected: English only (rewrite all text) and two languages from the start (every page twice).
  Source: yannawatsomon in chat, 2026-11-28.
- **No email in the first round.** What: an admin resets passwords; results show inside the site.
  Why: no email provider is set up and the foundation comes first. Trade-off: email addresses are
  not verified, and a winner who doesn't open the site doesn't learn the result. Alternative
  rejected: choosing an email provider now. Source: yannawatsomon in chat, 2026-11-28.
- **Rework lands as small pull requests into `main`.** What: each PR passes CI and the site still
  starts; no long-lived rework branch. Why: there are no real users yet, and with no deadline a
  long branch would drift. Trade-off: the live site shows unfinished work. Alternative rejected: a
  long-lived rework branch. Source: yannawatsomon in chat, 2026-11-28.

## Decisions — the class demo (confirmed 2026-11-29)

All from yannawatsomon in chat, 2026-11-29, with the design
[`2026-11-29-rights-and-item-review-design.md`](../specs/2026-11-29-rights-and-item-review-design.md).

- **lets-auction is coursework: the simplest flow that works from end to end comes first.** What:
  detail, such as real identity checks, is added later. Why: the app is for a class and has no
  real users. Trade-off: nothing it shows about a person can be trusted. Alternative rejected:
  building real verification before the rest of the app.
- **Identity is a mock step that passes at once.** What: a full name and a Thai mobile number,
  asked as made-up details, verify the account; no national ID, photo or OTP. Why: shows the
  step in the flow while collecting nothing sensitive. Trade-off: anyone passes. Alternative
  rejected: one combined application (the step disappears) and a review of identity before the
  right (two queues).
- **No asset upload for now; a right request carries an optional note.** What: the admin
  approves or rejects the request, with a reason for a rejection. Why: uploads need storage that
  isn't chosen. Trade-off: the admin judges without evidence. Alternative rejected: choosing
  file storage first.

Database, web stack, login and code layout are recorded in [`stack.md`](stack.md),
[`auth.md`](auth.md) and [`project-structure.md`](project-structure.md).

## Open questions

- Proposed, not confirmed: nobody starts new work in an area being reworked without asking the
  lead; every new ticket names the step it serves and needs the lead's agreement.
- Who the demo is for.
- Design reference for screens other than the home page and `/catalog`. Those two were decided on
  2026-11-29 (see [`product-catalog.md`](product-catalog.md)).
- Later: which documents prove identity and assets, if they are checked for real.
- Do bidding rights expire?
- Can admins set "who can see" separately from "who can bid", and which bid rules can they change?
- Delivery.
- Where uploaded files are stored, who can read them and how long they are kept.
