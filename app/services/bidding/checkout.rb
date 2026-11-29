module Bidding
  # What the payment pages may know and do about a winner's order: the seam from payment to
  # bidding (docs/decision/project-structure.md, ai/knowledge/payment-qr-mockup.md).
  #
  # Connects: OrderStore and Results. Called by the payment controllers (OrderCheckout).
  # Rules: only the order's buyer learns of it or pays it.
  module Checkout
    Facts = Data.define(:id, :lot_id, :title, :category, :amount_cents, :due_at, :status) do
      # Waiting for payment and not past its deadline.
      def payable?(now = Time.current) = status == "awaiting_payment" && now < due_at
    end

    module_function

    # The buyer's own order with this id, or nil.
    def find(id, buyer:)
      order = OrderStore.find(id)
      return unless order && order.buyer_id == buyer&.id

      item = order.lot.item
      Facts.new(id: order.id, lot_id: order.lot_id, title: item&.title || "สินค้า ##{order.lot.item_id}",
        category: item&.category, amount_cents: order.amount_cents, due_at: order.payment_due_at, status: order.status)
    end

    # Marks the order paid. Raises Bidding::Error, with a Thai message, when it can't be paid.
    def pay!(id, buyer:, reference:) = Results.pay!(order_id: id, buyer:, reference:)
  end
end
