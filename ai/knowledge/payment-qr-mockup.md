# Payment: QR and receipt mockup (#55)
Last verified: 2026-11-30

## Summary

A mock of PromptPay QR payment (#55): QR, countdown, simulated webhook and receipt. It has no
gateway, no payment table and no real QR (`docs/decision/scope.md`). The order a winner pays is
real; the money is not. `/payment` without `order` shows a made-up sample order, and the fee and
delivery amounts are made up too.

## A winner's order (2026-11-29)

`/payment?order=:id` shows the buyer their own order: the winning bid, the 5% buyer fee, delivery
and VAT (`MockPaymentOrder.for`). `OrderCheckout` loads it through `Bidding::Checkout`: login
needed, 404 for anyone else, and an order that isn't awaiting payment or is past its deadline goes
back to the result page. The QR carries the order id; only the buyer can open, renew or confirm
it. Confirming runs `Bidding::Checkout.pay!` under the QR store's lock (`confirm:`), so the QR is
paid only if the order was settled. No money moves.

## Details

- Picking "QR พร้อมเพย์" on `/payment` and submitting goes to `/payment/qr/:reference`. Other
  methods still show the demo notice.
- `MockQrPaymentStore` keeps each QR in memory: the exact amount from the server quote, a
  reference `QR` + 10 characters, a 10 minute lifetime, and a status of `pending`, `paid`,
  `failed` or `expired`. A restart forgets them. At most 500 are kept.
- The "จำลองผลจากธนาคาร" buttons POST `simulate`, which calls `apply_event!` the way a gateway
  webhook would: an expired or finished QR cannot be paid, a wrong amount fails, and an event id
  seen before changes nothing.
- `payment_qr_controller.js` counts down from the server's `seconds_left` and polls `status`
  every 4 seconds. When the QR is paid, it opens the receipt.
- Receipt numbers are sequential per process (`RC-2026-000001`). The receipt URL uses the QR
  reference, which is hard to guess, not the receipt number. "ดาวน์โหลด PDF" opens the browser's
  print dialog. Email to the buyer and the note to the seller are shown, not sent.
- The QR picture is drawn from the reference and is deliberately not scannable.

## Not done (needs a gateway decision first)

- Real PromptPay payload, a gateway, and webhook signature checks
- A server-made PDF with Thai fonts
- Sending email
- Storing payments and receipts in tables

## References

- `app/models/mock_qr_payment_store.rb`, `app/controllers/payment_qrs_controller.rb`,
  `app/views/payment_qrs/`, `test/integration/payment_qr_flow_test.rb`
