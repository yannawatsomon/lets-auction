# Loads what the catalog page shows: the lots the viewer may see, filtered, sectioned and paged.
#
# Connects: included by HomeController, CatalogController and CatalogPreviewsController; lots come
#   from Catalog::Inventory.
module CatalogPage
  extend ActiveSupport::Concern

  private

  def prepare_catalog(url:, overview: false)
    @now = Time.current
    @catalog_url = url
    @catalog_overview = overview
    page_attributes = Catalog::Pagination::FIELDS.to_h { |field| [ field, params[field] ] }
    @pagination = Catalog::Pagination.new(page_attributes)
    @pagination.valid?
    attributes = Catalog::Filters::FIELDS.to_h { |field| [ field, params[field] ] }
    @filters = Catalog::Filters.new(attributes, categories: [])
    lots = Catalog::Inventory.call(viewer: current_user, now: @now)
    @categories = lots.map(&:category).uniq.sort
    @filters = Catalog::Filters.new(attributes, categories: @categories)
    @sections = @filters.sections(lots: lots, now: @now)
    if @filters.errors.any? || @pagination.errors.any?
      @sections = @sections.transform_values { [] }
      response.status = :unprocessable_content
    end
    @highlights = Catalog::Highlights.call(sections: @sections)
  rescue Catalog::InventoryUnavailable
    @categories = [ @filters.category ].reject(&:empty?)
    @sections = {}
    @catalog_load_error = true
    response.status = :service_unavailable
  end
end
