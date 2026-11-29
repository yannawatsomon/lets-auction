module ProductOnboarding
  # Product onboarding runs on mock data (ai/knowledge/product-onboarding-integration-points.md),
  # so its pages exist only in development and test until the items table replaces them
  # (foundation PR 4).
  class BaseController < ApplicationController
    layout "product_onboarding"
    before_action { head :not_found unless Rails.env.local? }
  end
end
