module Admin
  module Bidding
    # Base for the bidding admin pages (/admin/bidding/...). The layout and the admin check come
    # from Admin::BaseController.
    class BaseController < ::Admin::BaseController
      include BiddingAudit

      rescue_from Auction::Error do |e|
        redirect_back_or_to admin_bidding_auctions_path, alert: e.message
      end
    end
  end
end
