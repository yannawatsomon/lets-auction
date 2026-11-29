# Which order a payment page is about (docs/plans/2026-11-29-winner-payment.md): the logged-in
# buyer's own order, or the public sample when none is named.
#
# Connects: PaymentsController and PaymentQrsController. Reads bidding through Bidding::Checkout.
# Rules: a named order needs a login, and is 404 to anyone but its buyer.
module OrderCheckout
  extend ActiveSupport::Concern

  private

  # Sets @order (and @checkout for a real order), or answers with the login page or 404.
  def load_order(id)
    return @order = MockPaymentOrder.demo if id.nil?

    require_login
    return if performed?

    @checkout = Bidding::Checkout.find(id, buyer: current_user) if id.is_a?(String)
    return head(:not_found) unless @checkout

    @order = MockPaymentOrder.for(@checkout)
  end

  # An order that can't be paid any more is explained on the buyer's result page.
  def refuse_unpayable
    return if @checkout.nil? || @checkout.payable?

    redirect_to result_bidding_lot_path(@checkout.lot_id), status: :see_other,
      alert: "คำสั่งซื้อนี้ชำระไม่ได้แล้ว (ชำระแล้ว สละสิทธิ์ หรือหมดเวลา)"
  end
end
