# /catalog: every lot the viewer may see, by status, with load more
# (docs/decision/product-catalog.md). CatalogPage loads and filters them.
class CatalogController < ApplicationController
  include CatalogPage

  def index
    prepare_catalog(url: catalog_path)
  end
end
