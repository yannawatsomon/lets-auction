# A winner paying their own order (ai/knowledge/payment-qr-mockup.md): who reaches it, what
# the amount is, when it can be paid and what paying does.
require "test_helper"

class WinnerPaymentTest < ActionDispatch::IntegrationTest
  WINNER = 21
  SECOND = 22

  setup do
    MockQrPaymentStore.reset!
    auction = Auction.create!(title: "งาน", auction_type: "sealed_first_price", starts_at: 1.hour.from_now,
      ends_at: 1.day.from_now, created_by_id: 1)
    @item = item(203)
    @lot = auction.add_item!(@item)
    auction.schedule!
    at = (auction.starts_at + 1.minute).change(usec: 0)
    { WINNER => 20_000_00, SECOND => 10_000_00 }.each do |id, extra|
      AuctionParticipant.register!(auction:, user: user(id))
      Bidding::PlaceSealedBid.call(lot: @lot, user: user(id), amount_text: Baht.format(@lot.min_price_cents + extra),
        idempotency_key: "k#{id}", now: at)
    end
    Bidding::CloseAuction.call(auction:, now: auction.ends_at)
    travel_to auction.ends_at + 1.hour
    @order = Bidding::Results.approve!(auction:, admin: user(1)).sole
  end

  # The winning bid with the 5% fee, and 7% VAT on the sum, with delivery when shipped.
  def total(delivery: 0)
    subtotal = @order.amount_cents + (@order.amount_cents * 5 + 50) / 100 + delivery
    subtotal + (subtotal * 7 + 50) / 100
  end

  def start_qr(delivery_method: "self_pickup")
    post "/payment/preview", params: { order: @order.id, payment_method: "qr", delivery_method: }
    MockQrPaymentStore.payments.values.last
  end

  def simulate(payment, outcome = "paid", **params)
    post payment_qr_simulate_path(payment.reference), params: { outcome:, **params }, as: :json
  end

  def assert_unpaid(status = "awaiting_payment")
    assert_equal status, @order.reload.status
    assert_not_equal "sold", @lot.reload.status
    assert_not @item.reload.sold?
  end

  test "the winner's result page leads to their order's payment page" do
    login WINNER
    get result_bidding_lot_path(@lot)
    assert_select "a[href=?]", payment_path(order: @order.id), "ไปชำระเงิน"

    get payment_path(order: @order.id)
    assert_response :success
    assert_select "h2", @item.title
    [ baht(@order.amount_cents), baht((@order.amount_cents * 5 + 50) / 100), baht(total) ].each do |amount|
      assert_includes response.body, amount
    end
    assert_select "input[type=hidden][name=order][value=?]", @order.id.to_s
    assert_select "[data-payment-quote-url-value=?]", "/payment/quote?order=#{@order.id}"
    assert_not_includes response.body, "แหวนเพชรเม็ดใหญ่"
    assert_select ".payment-demo-tag", "ชำระเงินจำลอง"
    assert_select ".payment-item-image svg.catalog-art[data-art=?]", CatalogHelper::ART_KEYS.fetch(@item.category, "vase")
  end

  test "the quote answers with the order's amounts" do
    login WINNER
    get "/payment/quote", params: { order: @order.id, delivery_method: "shipping" }
    assert_equal total(delivery: 50_000), response.parsed_body["total_satang"]
  end

  test "paying the QR pays the order, sells the item and gives a receipt" do
    login WINNER
    payment = start_qr(delivery_method: "shipping")
    assert_equal [ @order.id, total(delivery: 50_000) ], [ payment.order_id, payment.amount_satang ]
    get payment_qr_path(payment.reference)
    assert_response :success
    assert_select "a.payment-modal-close[href=?]", payment_path(delivery_method: "shipping", order: @order.id)

    simulate(payment, event_id: "e1")
    assert_equal "paid", response.parsed_body["status"]
    assert_equal "paid", @order.reload.status
    assert_equal "sold", @lot.reload.status
    assert @item.reload.sold?
    audit = AuditLog.find_by!(action: "order.paid")
    assert_equal [ WINNER, payment.reference ], [ audit.actor_id, audit.data["reference"] ]

    simulate(payment, event_id: "e1")
    simulate(payment, event_id: "e2")
    assert_equal 1, AuditLog.where(action: "order.paid").count

    get payment_qr_receipt_path(payment.reference)
    assert_response :success
    assert_includes response.body, @item.title
    get result_bidding_lot_path(@lot)
    assert_select "h1", /ชำระเงินเรียบร้อย/
  end

  test "the amount comes from the order, not the request" do
    login WINNER
    post "/payment/preview", params: { order: @order.id, payment_method: "qr", delivery_method: "self_pickup",
      total_satang: 1, amount_cents: 1 }
    assert_equal total, MockQrPaymentStore.payments.values.sole.amount_satang
  end

  test "a wrong amount or a refusal leaves the order unpaid" do
    login WINNER
    %w[amount_mismatch failed expire].each do |outcome|
      simulate(start_qr, outcome)
      assert_unpaid
    end
  end

  test "a guest is sent to log in, and nobody else reaches the order" do
    login WINNER
    payment = start_qr
    sign_out
    [ -> { get payment_path(order: @order.id) }, -> { get payment_qr_path(payment.reference) },
      -> { post payment_qr_renew_path(payment.reference) } ].each do |request|
      request.call
      assert_redirected_to new_accounts_session_path
    end
    simulate(payment)
    assert_response :unauthorized

    [ SECOND, 1 ].each do |id|
      login id
      [ -> { get payment_path(order: @order.id) }, -> { get "/payment/quote", params: { order: @order.id, delivery_method: "shipping" } },
        -> { post "/payment/preview", params: { order: @order.id, payment_method: "qr", delivery_method: "self_pickup" } },
        -> { get payment_qr_path(payment.reference) }, -> { get payment_qr_status_path(payment.reference) },
        -> { simulate(payment) }, -> { post payment_qr_renew_path(payment.reference) },
        -> { get payment_qr_receipt_path(payment.reference) } ].each do |request|
        request.call
        assert_response :not_found
      end
    end
    assert_unpaid
    assert_equal 1, MockQrPaymentStore.payments.size
  end

  test "a missing or garbled order is not found" do
    login WINNER
    [ "0", "abc", [ @order.id.to_s ], { id: @order.id.to_s } ].each do |bad|
      get payment_path, params: { order: bad }
      assert_response :not_found, bad.inspect
    end
  end

  test "an expired, declined or paid order can't be opened for payment" do
    login WINNER
    %w[expired declined paid].each do |status|
      @order.update_columns(status:, closed_at: Time.current)
      get payment_path(order: @order.id)
      assert_redirected_to result_bidding_lot_path(@lot.id), status
    end
  end

  test "past the deadline the order can't be paid, even before it expires" do
    login WINNER
    payment = start_qr
    travel_to @order.payment_due_at + 1.second
    # A QR made in time would have run out; make one that hasn't.
    late = MockQrPaymentStore.create!(amount_satang: payment.amount_satang, delivery_method: "self_pickup", order_id: @order.id)
    login WINNER
    get payment_path(order: @order.id)
    assert_redirected_to result_bidding_lot_path(@lot.id)
    simulate(late)
    assert_equal "failed", response.parsed_body["status"]
    assert_match "หมดเวลา", response.parsed_body["message"]
    assert_unpaid
  end

  test "a QR made earlier can't pay an order that was declined since" do
    login WINNER
    payment = start_qr
    Bidding::Results.decline!(order_id: @order.id, buyer: user(WINNER))
    simulate(payment)
    assert_equal "failed", response.parsed_body["status"]
    assert_unpaid("declined")
    assert_equal "awaiting_payment", Order.find_by!(buyer_id: SECOND).status
    post payment_qr_renew_path(payment.reference)
    assert_redirected_to result_bidding_lot_path(@lot.id)
  end

  test "a second QR can't pay an order twice" do
    login WINNER
    first = start_qr
    second = start_qr
    simulate(first)
    simulate(second)
    assert_equal "failed", response.parsed_body["status"]
    assert_equal 1, AuditLog.where(action: "order.paid").count
  end

  # A restart forgets every QR; a buyer must not land on the sample order and read it as theirs.
  test "a logged-in buyer whose QR is gone is sent to their bids, not the sample order" do
    login WINNER
    payment = start_qr
    MockQrPaymentStore.reset!
    [ payment_qr_path(payment.reference), payment_qr_receipt_path(payment.reference) ].each do |page|
      get page
      assert_redirected_to bidding_bids_path
      follow_redirect!
      assert_select ".bidding-flash--alert", /ไม่พบ QR/
    end
    assert_unpaid
  end

  test "the sample page stays public and touches no order" do
    get payment_path
    assert_response :success
    assert_select ".payment-demo-tag", "ข้อมูลตัวอย่าง"
    assert_select "input[name=order]", count: 0
    post "/payment/preview", params: { payment_method: "qr", delivery_method: "self_pickup" }
    sample = MockQrPaymentStore.payments.values.sole
    assert_nil sample.order_id
    simulate(sample)
    assert_equal "paid", response.parsed_body["status"]
    assert_unpaid
  end

  def baht(satang) = ApplicationController.helpers.baht(satang)
end
