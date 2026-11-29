# The payment page, its live quote and the choice of method (#45). With ?order= it is a winner's
# own order (docs/plans/2026-11-29-winner-payment.md); without, the public sample.
#
# Connects: OrderCheckout loads the order; a QR choice makes a MockQrPaymentStore payment.
# Rules: amounts come from the order, never the request.
class PaymentsController < ApplicationController
  include OrderCheckout

  before_action :set_order
  before_action :refuse_unpayable

  def show
    @delivery_method = params[:delivery_method].presence || "self_pickup"
    return render_invalid_delivery_method unless PaymentQuote::DELIVERY_METHODS.include?(@delivery_method)

    @payment_submission = PaymentSubmission.new(
      payment_method: "qr",
      delivery_method: @delivery_method
    )
    prepare_page
  end

  def quote
    @delivery_method = params[:delivery_method]
    @quote = @order.quote(delivery_method: @delivery_method)
    render json: quote_payload
  rescue ArgumentError
    render json: { error: "delivery_method is invalid" }, status: :unprocessable_entity
  end

  def preview
    attributes = params.permit(
      :payment_method, :delivery_method, :tax_invoice, :tax_id, :branch, :address, :email
    )
    @payment_submission = PaymentSubmission.new(attributes)
    @delivery_method = @payment_submission.delivery_method
    return render_invalid_delivery_method unless PaymentQuote::DELIVERY_METHODS.include?(@delivery_method)

    prepare_page
    if @payment_submission.valid? && @payment_submission.payment_method == "qr"
      payment = MockQrPaymentStore.create!(amount_satang: @quote.total_satang,
        delivery_method: @delivery_method, email: @payment_submission.email, order_id: @order.order_id)
      redirect_to payment_qr_path(payment.reference)
    elsif @payment_submission.valid?
      @demo_notice = "นี่เป็นหน้าทดลอง ยังไม่มีการเรียกเก็บเงินจริง"
      render :show
    else
      render :show, status: :unprocessable_entity
    end
  end

  private

  def set_order
    load_order(params[:order].presence)
  end

  def prepare_page
    @quote = @order.quote(delivery_method: @delivery_method)
  end

  def quote_payload
    {
      subtotal_satang: @quote.subtotal_satang,
      vat_satang: @quote.vat_satang,
      shipping_fee_satang: @delivery_method == "shipping" ? @order.shipping_fee_satang : 0,
      total_satang: @quote.total_satang
    }
  end

  def render_invalid_delivery_method
    render plain: "Invalid delivery method", status: :unprocessable_entity
  end
end
