module Bidding
  # The one way offers and orders are read and written after results are approved (#36,
  # docs/plans/2026-11-29-orders-table.md).
  #
  # Connects: Order and LotDisqualification. Called by Bidding::Results, the result pages and the
  #   sweep job; the ranking comes from the bids (AuctionLot#results).
  # Rules: a lot is offered to its best-ranked bidder who hasn't had an offer and isn't
  #   disqualified, one open offer at a time. An order closes once, from awaiting payment.
  module OrderStore
    PAYMENT_WINDOW = 48.hours

    module_function

    # For tests and the demo: forgets every order and disqualification.
    def reset!
      Order.delete_all
      LotDisqualification.delete_all
    end

    def find(id) = Order.find_by(id:)

    def for_lot(lot_id) = Order.where(lot_id:).order(:rank).to_a

    def for_buyer(user_id) = Order.where(buyer_id: user_id).order(offered_at: :desc, id: :desc).to_a

    def current_for_lot(lot_id) = Order.find_by(lot_id:, status: "awaiting_payment")

    def all_due(now) = Order.where(status: "awaiting_payment", payment_due_at: ..now).to_a

    # Admin took a bidder out before approving (the reason also goes to the audit trail).
    def disqualify!(lot_id, user_id, reason)
      LotDisqualification.find_or_initialize_by(lot_id:, user_id:).update!(reason:)
    end

    def disqualified(lot_id) = LotDisqualification.where(lot_id:).pluck(:user_id, :reason).to_h

    # Offers the lot to the next bidder. Returns the new order, or nil when nobody is left or an
    # offer is already open or paid. The lot's row is locked, so offers are made one at a time.
    def offer_next!(lot, now:)
      Order.transaction do
        AuctionLot.lock.find(lot.id)
        earlier = for_lot(lot.id)
        next nil if earlier.any? { |order| order.awaiting_payment? || order.paid? }

        out = earlier.map(&:buyer_id) + disqualified(lot.id).keys
        result = lot.results.find { |r| !out.include?(r.user_id) }
        next nil unless result

        Order.create!(lot:, buyer_id: result.user_id, seller_id: lot.item.seller_id,
          amount_cents: result.amount_cents, rank: result.rank, offered_at: now,
          payment_due_at: now + PAYMENT_WINDOW, status: "awaiting_payment")
      end
    end

    # Moves an awaiting order to paid, expired or declined. Returns the order, or nil if it was no
    # longer awaiting payment: the update only touches a waiting row, so one caller wins.
    def close!(id, status, now:)
      unless Order::STATUSES.include?(status) && status != "awaiting_payment"
        raise ArgumentError, "unknown status #{status}"
      end

      changed = Order.where(id:, status: "awaiting_payment").update_all(status:, closed_at: now, updated_at: now)
      find(id) if changed == 1
    end
  end
end
