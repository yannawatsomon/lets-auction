# Development-only copy of the home page at /catalog-preview; 404 anywhere else.
class CatalogPreviewsController < ApplicationController
  include CatalogPage

  def show
    return head :not_found unless Rails.env.development?

    prepare_catalog(url: "/catalog-preview", overview: true)
  end
end
