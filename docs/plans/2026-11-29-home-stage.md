# Home page stage and catalog restyle

Short design and plan. The project lead chose it on 2026-11-29 from four mockups ("stage"
variant), with these answers: drawn art per category until uploads exist; home and `/catalog`
only; build it through to production.

## Design

- Visual system: white ground, ink text, one purple call-to-action (`#5645d4`), deep navy
  (`#070f24`, `#0a1530`), pastel tints per category, 8px buttons, 12px cards. Inter with
  IBM Plex Sans Thai. Scoped to `.catalog-preview`; other modules keep the cream and gold look.
- `/`: a dark stage on top. The highlights (at most five ongoing lots, highest starting price
  first) are slides: facts and countdown on the left, the drawing on a pedestal on the right,
  thumbnails below to choose a slide. Without JavaScript the slides scroll sideways.
- Empty stage when nothing is ongoing (the live site today): an empty pedestal and links to the
  auctions and the rights page.
- Then the filters and the three status sections. Ongoing and ended lots are tiles; on the
  overview, upcoming lots are rows.
- Header on both pages: brand, links to auctions, selling and "my bids", and the account links.
- Art: one inline SVG per item category, an "other" drawing for anything else, always captioned
  as an illustration because it is not the item.

## Kept as it is

Filters, pagination, load more, the 30-second refresh, highlight rules, every text the tests
read, and the data the catalog receives (no current price, no bid count).

## Changed on purpose

- The refresh controller now replaces several result regions (the stage is above the filters),
  keeps the chosen slide, and still waits while focus is inside a region.
- The countdown controller gets `reload` (default true); the stage turns it off.

This replaces the look from #102 and #104 (`Nutthavara`), reusing their carousel and cards.

## Tasks

1. Art per category and the card (`catalog/_art`, helper, card tests).
2. Header, stage and rail (views, carousel and refresh controllers, controller tests, JS tests).
3. Styles (`catalog.css`, `catalog_preview.css`).
4. Changelog, full checks, browser check at desktop and phone width.

## Review focus

- No ongoing lot, one ongoing lot, five ongoing lots; very long titles; a phone screen.
- Keyboard use of the thumbnails; reduced motion; refresh while a thumbnail has focus.
- A category the art does not know, including `อื่นๆ` from the feed.
