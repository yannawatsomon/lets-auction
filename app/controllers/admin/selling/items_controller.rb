module Admin
  module Selling
    # The admin's review of items sellers sent (docs/decision/product-onboarding.md).
    #
    # Connects: ::Selling::ItemReviews holds the rules and the messages; written ::Selling because
    #   Selling alone means this admin namespace here.
    # Rules: only the note and the version of the page come from a form. The contact channel is
    #   never shown to an admin.
    class ItemsController < ::Admin::BaseController
      PER_PAGE = 50
      around_action :in_thai

      # Longest waiting first, so deciding the ones shown brings up the rest.
      def index
        @waiting = ::Selling::ItemReviews.waiting_count
        @items = ::Selling::ItemReviews.waiting.includes(:seller).limit(PER_PAGE)
      end

      def show
        @item = Item.includes(:seller, reviews: :admin).find_by(id: params[:id])
        head :not_found unless @item
      end

      def approve = decide("approved")

      def reject = decide("rejected")

      def request_info = decide("info_requested")

      private

      def in_thai(&) = I18n.with_locale(:th, &)

      # A refusal goes back to the item, so the admin reads it as it is now.
      def decide(decision)
        note, lock_version = params.values_at(:note, :lock_version).map { |value| value if value.is_a?(String) }
        ::Selling::ItemReviews.decide!(params[:id], admin: current_user, decision:, note:, lock_version:)
        redirect_to admin_selling_items_path, notice: t(".done"), status: :see_other
      rescue ::Selling::ItemReviews::Error => e
        back = Item.exists?(id: params[:id]) ? admin_selling_item_path(params[:id]) : admin_selling_items_path
        redirect_to back, alert: e.message, status: :see_other
      end
    end
  end
end
