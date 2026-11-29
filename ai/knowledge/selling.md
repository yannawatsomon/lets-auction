# Selling: items
Last verified: 2026-11-29

## Summary

A seller lists an item at `/selling`, an admin approves it (in the console for now), and bidding
takes approved ones. Decisions: `docs/decision/product-onboarding.md`.

## Details

### Code

| Part | Where |
|---|---|
| Table and status rules | `app/models/item.rb` |
| Seller pages (list, form, withdraw, resubmit) | `Selling::ItemsController`, `app/views/selling/`, text in `config/locales/selling.th.yml` |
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

### Reviewing items in the console

There is no review page yet. On the live site a person does this in the app service's console
(agents don't, unless asked):

```ruby
Item.where(status: "pending_review").order(:id).pluck(:id, :title)
```

Run one block, with both of its change lines: the audit row is the only record of who was reviewed.

```ruby
item = Item.find(<id>)
item.transition!(:approved)
AuditLog.record!(action: "item.approved", entity: item)
```

To turn an item down use `:rejected` with `"item.rejected"`; to ask the seller for more use
`:info_requested` with `"item.info_requested"`. There is nowhere to write a reason yet, so tell
the seller yourself.

## Gotchas

- Change a status only with `transition!`. A plain `update(status:)` skips the rules; the database
  only checks that the value is a status.
- An auction is offered only approved items whose seller still holds the selling right
  (`AuctionItems.offerable?`), and judges them again, locked, when it is scheduled.
- An item that is in a lot can't be deleted (foreign key), and neither can a user who has items.
- Items have no files yet.

## References

- `docs/decision/product-onboarding.md`, `docs/design/product-onboarding-flow.md`,
  [`mock-data.md`](mock-data.md), [`accounts.md`](accounts.md)
