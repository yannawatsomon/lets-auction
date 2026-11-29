# The amounts of one order, in satang (#45): winning bid, buyer premium and, for courier
# delivery, the fee; then VAT 7%.
#
# Connects: built by MockPaymentOrder#quote for the payment page, the QR and the receipt.
# Rules: computed on the server only, from the order and never from the request.
class PaymentQuote
  VAT_PERCENT = 7
  DELIVERY_METHODS = %w[self_pickup shipping].freeze

  attr_reader :subtotal_satang, :vat_satang, :total_satang

  def initialize(winning_bid_satang:, buyer_premium_satang:, shipping_fee_satang:, delivery_method:)
    unless DELIVERY_METHODS.include?(delivery_method)
      raise ArgumentError, "delivery method is invalid"
    end

    [ winning_bid_satang, buyer_premium_satang, shipping_fee_satang ].each do |amount|
      raise ArgumentError, "amount must be a non-negative integer" unless amount.is_a?(Integer) && amount >= 0
    end

    delivery_fee = delivery_method == "shipping" ? shipping_fee_satang : 0
    @subtotal_satang = winning_bid_satang + buyer_premium_satang + delivery_fee
    @vat_satang = (@subtotal_satang * VAT_PERCENT + 50) / 100
    @total_satang = @subtotal_satang + @vat_satang
  end
end
