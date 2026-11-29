# Project structure

**Status:** Decided (2026-11-28) · **Effort:** M · **Deadline risk:** Low — modules move as they are reworked

## Context

The app grew milestone by milestone (catalog, payment, user onboarding, product onboarding,
bidding) and each team picked its own layout for names, files and data. Nothing says where a new
module goes or how modules may reach each other, and bidding is the only one with written
naming rules (`ai/knowledge/bidding-conventions.md`). What exists today is in
[`AGENTS.md`](../../AGENTS.md). This file proposes the rules;
it is about how the code is laid out, not about anyone's agent workflow or tools.

## Decisions

Confirmed by yannawatsomon in chat, 2026-11-28, with the module list and layering below. The code
does not follow them yet.

- **Modules: `accounts`, `selling`, `catalog`, `bidding`, `payments`, `admin`.** What:
  `accounts` (sign-up, login, identity, rights) at `/accounts`; `selling` (items a seller
  submits) at `/selling`; `catalog` at `/`; `bidding` at `/bidding`; `payments` at `/payments`;
  admin pages at `/admin/<module>` with one shared admin layout. Why: one name per area of the
  product. Trade-off: user onboarding, product onboarding and payment are renamed. Alternative
  rejected: keeping today's names. Source: yannawatsomon, 2026-11-28.
- **Tables in `app/models/`, rules in `app/services/<module>/`.** What: shared records (users,
  items) are plain models; multi-step operations and business rules live in the module's
  services, as bidding does. Why: one place to look for a rule. Trade-off: existing rules in
  models move. Alternative rejected: rules in each model. Source: yannawatsomon, 2026-11-28.

- **A module is one milestone with one short name, and everything it adds carries that name.**
  What: URL prefix, route helpers, controller namespace, view directory, layout, CSS prefix,
  helper methods, `app/services/<module>/` and jobs all use the same name, as bidding already
  does (`bidding-conventions.md` is the template). Why: names can't clash and a module can be
  found by searching its name. Trade-off: some existing code (user onboarding, payment) doesn't
  match yet. Alternative rejected: renaming everything at once (a big PR that conflicts with
  every open branch); instead, rename a module when it is reworked.
- **Modules reach each other only through a named seam.** What: one class or method per
  direction, documented in the seams table of `AGENTS.md` (today `AuctionItems`,
  `BuyerStanding`, `Bidding::CatalogFeed`, `Bidding::Checkout`). A module does not read another module's tables,
  stores or private classes directly, and a seam returns only what the other side needs (the
  catalog feed never carries bid amounts). Why: the consumer changes in one place when the
  producer's mock data becomes a real table. Trade-off: one more small class per link.
  Alternative rejected: calling models across modules freely (what makes mock-data replacement
  touch every module).
- **Shared platform code is listed, and changed with care.** What: the shared parts named in
  `AGENTS.md`. A module may add to `application.css` or the shared helpers only if the
  addition is generic; colours and corners come from `tokens.css`; module-specific styles go in the module's own stylesheet and are scoped
  to it (Propshaft loads all stylesheets on every page). Why: one module's selector must not
  restyle another module's page.
- **Mock data stays behind its seam and is listed.** What: every mock store says what it fakes
  in its file header (the `Mock` slot) and is listed in `AGENTS.md`. Why: the mock layer is temporary
  and is the main coupling between modules today.
- **Where things are written down.** What: the cross-module picture is
  `AGENTS.md`; per-module naming and gotchas go in
  `ai/knowledge/<module>-conventions.md`; choices with a reason go in `docs/decision/`. Update
  the map when a seam, URL prefix or layout is added or changed.

## Rules / examples

Module `selling`: `/selling`, helpers `selling_*`, controllers `Selling::*` and
`Admin::Selling::*`, views `app/views/selling/` and `app/views/admin/selling/`, `selling.css`
with `selling-*` classes, `app/services/selling/`.

## Open questions

- ~~Whether the landing page stays inside `catalog` or becomes its own page~~ It stays inside
  `catalog` (2026-11-29, see [`product-catalog.md`](product-catalog.md)).
