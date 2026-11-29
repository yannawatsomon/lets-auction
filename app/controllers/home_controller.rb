# The home page: the stage and one row per status (docs/decision/product-catalog.md).
# CatalogPage loads and filters the lots.
class HomeController < ApplicationController
  include CatalogPage

  def index
    prepare_catalog(url: root_path, overview: true)
  end
end
