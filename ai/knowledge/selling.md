# Selling: items
Last verified: 2026-11-29

## Summary

A seller lists an item at `/selling`, an admin reviews it at `/admin/selling/items`, and bidding
takes approved ones. Decisions: `docs/decision/product-onboarding.md`.

## Details

### Code

| Part | Where |
|---|---|
| Table and status rules | `app/models/item.rb` |
| Seller pages (list, form, withdraw, resubmit) | `Selling::ItemsController`, `app/views/selling/`, text in `config/locales/selling.th.yml` |
| Review decisions | `Selling::ItemReviews`, `ItemReview` (`item_reviews`) |
| Admin review pages | `Admin::Selling::ItemsController`, `app/views/admin/selling/` |
| What bidding may take | `app/models/auction_items.rb` |
| Sample items (development and test) | `db/sample_items.yml`, `Selling::SampleItems`, loaded by `bin/rails db:seed` and by the test fixtures |
| Upload limits, unused until files come back | `Selling::UploadPolicy` |

### Statuses

| From | To |
|---|---|
| `pending_review` | `approved`, `rejected`, `info_requested`, `withdrawn` |
| `info_requested` | `pending_review`, `withdrawn` |
| `approved` | `withdrawn`, `in_auction` |
| `in_auction` | `sold`, `approved` |
| `rejected`, `sold`, `withdrawn` | none |

The seller edits only while `pending_review` or `info_requested`. Scheduling an auction moves its
items to `in_auction`; a cancelled auction or an unsold lot moves them back; payment marks them
`sold`.

### Review

An admin opens an item waiting for review and approves it, turns it down or asks for more; the
last two need a note of at most 1000 characters. Any admin may review any item. Each decision is a
row that is never changed, plus an audit row (`item.approved`, `item.rejected`,
`item.info_requested`). The seller reads the latest note on the list and the edit page. Nobody is
notified of a change.

## Gotchas

- Decide a review only through `Selling::ItemReviews.decide!`, and change any other status only
  with `transition!`. A plain `update(status:)` skips the rules; the database only checks that the
  value is a status.
- `items.lock_version` turns on Rails optimistic locking: saving an object loaded before another
  change raises `ActiveRecord::StaleObjectError`. `transition!` and `revise!` reload under a lock,
  so they are safe. `update_columns` doesn't raise the number.
- An auction is offered only approved items whose seller still holds the selling right
  (`AuctionItems.offerable?`), and judges them again, locked, when it is scheduled.
- An item that is in a lot or has a review can't be deleted (foreign keys), and neither can a
  user who has items or has reviewed one.
- Items have no files yet.

## References

- `docs/decision/product-onboarding.md`, `docs/design/product-onboarding-flow.md`,
  [`mock-data.md`](mock-data.md), [`accounts.md`](accounts.md)
