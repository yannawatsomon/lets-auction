# Product direction

**Status:** Decided (2026-11-28) · **Effort:** L · **Deadline risk:** High — the current code follows the older design and the deadline is not set

## Context

Each milestone was built separately on its own mock data, and the pieces don't form one path from
listing an item to paying for it. This file records the product-wide choices. The plain-language
version for the team is [`ai/context/project.md`](../../ai/context/project.md). It changes
earlier choices in [`user-onboarding.md`](user-onboarding.md), [`bidding.md`](bidding.md) and
[`scope.md`](scope.md); the code has not changed yet.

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
- **Bidding right: an admin checks proof of assets once; pass means the user may bid.** What:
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

## Open questions

- Proposed, not confirmed: nobody starts new work in an area being reworked without asking the
  lead; every new ticket names the step it serves and needs the lead's agreement.
- Deadline, and who the demo is for. Blocks the cut-line for each step.
- Which documents prove identity and assets, and does an admin check identity by hand?
- Does the 4-step onboarding keep its income and score steps now that the grade gates nothing?
- Do bidding rights expire?
- Can admins set "who can see" separately from "who can bid", and which bid rules can they change?
- Result notifications and delivery.
- Production database (`stack.md`, `deployment.md`) and login (`auth.md`).
