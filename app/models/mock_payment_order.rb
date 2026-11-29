# The order a payment page shows (#45, ai/knowledge/payment-qr-mockup.md): the public sample,
# or a winner's own order with the same sample fee, delivery and pickup details.
#
# Connects: built by OrderCheckout from Bidding::Checkout facts; quoted by PaymentQuote.
# Mock: delivery, pickup and the 5% buyer fee are made-up numbers; there is no gateway.
class MockPaymentOrder
  BUYER_PREMIUM_PERCENT = 5
  SHIPPING_FEE_SATANG = 50_000

  # Delivery and pickup are the same sample text for every order.
  DELIVERY = {
    shipping_fee_satang: SHIPPING_FEE_SATANG,
    pickup_location: "ศูนย์รับสินค้า Lets Auction, กรุงเทพฯ",
    pickup_hours: "จันทร์ถึงเสาร์ 09:00 ถึง 18:00 น.",
    pickup_time_slot: "เลือกวันและเวลารับสินค้าหลังชำระเงิน",
    shipping_address: "ที่อยู่จัดส่งตัวอย่าง (เพิ่มที่อยู่จริงภายหลัง)",
    shipping_carrier: "ขนส่งมาตรฐาน (ตัวอย่าง)"
  }.freeze

  attr_reader :item_title, :item_category, :item_image_alt, :winning_bid_satang, :buyer_premium_satang,
    :shipping_fee_satang, :pickup_location, :pickup_hours, :pickup_time_slot,
    :shipping_address, :shipping_carrier, :order_id, :due_at

  def self.demo
    new(
      **DELIVERY,
      item_title: "แหวนเพชรเม็ดใหญ่ (ตัวอย่าง)",
      item_category: "อัญมณี",
      item_image_alt: "ภาพตัวอย่างแหวนเพชร",
      winning_bid_satang: 10_000_000,
      buyer_premium_satang: 500_000
    )
  end

  # A winner's order, from Bidding::Checkout facts.
  def self.for(checkout)
    new(
      **DELIVERY,
      order_id: checkout.id,
      due_at: checkout.due_at,
      item_title: checkout.title,
      item_category: checkout.category,
      item_image_alt: "ยังไม่มีรูปของ #{checkout.title}",
      winning_bid_satang: checkout.amount_cents,
      buyer_premium_satang: (checkout.amount_cents * BUYER_PREMIUM_PERCENT + 50) / 100
    )
  end

  def initialize(item_title:, item_category:, item_image_alt:, winning_bid_satang:, buyer_premium_satang:,
    shipping_fee_satang:, pickup_location:, pickup_hours:, pickup_time_slot:,
    shipping_address:, shipping_carrier:, order_id: nil, due_at: nil)
    @order_id = order_id
    @due_at = due_at
    @item_title = item_title
    @item_category = item_category
    @item_image_alt = item_image_alt
    @winning_bid_satang = winning_bid_satang
    @buyer_premium_satang = buyer_premium_satang
    @shipping_fee_satang = shipping_fee_satang
    @pickup_location = pickup_location
    @pickup_hours = pickup_hours
    @pickup_time_slot = pickup_time_slot
    @shipping_address = shipping_address
    @shipping_carrier = shipping_carrier
  end

  # A winner's order rather than the public sample.
  def real? = !order_id.nil?

  def quote(delivery_method:)
    PaymentQuote.new(
      winning_bid_satang: winning_bid_satang,
      buyer_premium_satang: buyer_premium_satang,
      shipping_fee_satang: shipping_fee_satang,
      delivery_method: delivery_method
    )
  end
end
