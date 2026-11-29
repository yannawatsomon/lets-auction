# Labels, links and drawings for the catalog pages (docs/decision/product-catalog.md).
module CatalogHelper
  # The drawing (catalog/_art) for each item category, until items have photos. "อื่น ๆ", the
  # feed's "อื่นๆ" and any category without a drawing of its own share the vase.
  ART_KEYS = {
    "อัญมณี" => "ring", "นาฬิกา" => "watch", "ศิลปะ" => "painting", "ของสะสม" => "stamp",
    "ยานยนต์" => "motorcycle", "เฟอร์นิเจอร์" => "chair", "อิเล็กทรอนิกส์" => "radio", "กล้อง" => "camera"
  }.freeze

  def catalog_art_key(category) = ART_KEYS.fetch(category, "vase")

  # Whether the visitor narrowed the list. date_field alone narrows nothing.
  def catalog_filtered?(filters)
    %i[q category status auction_type from to].any? { |field| filters.public_send(field).present? }
  end

  def catalog_status_label(status)
    { ongoing: "กำลังประมูล", upcoming: "ยังไม่เริ่ม", ended: "จบแล้ว" }.fetch(status.to_sym)
  end

  def catalog_auction_label(auction_type)
    { "english" => "English", "sealed_first_price" => "First-price sealed-bid" }.fetch(auction_type)
  end

  def catalog_local_path(path)
    path if path.is_a?(String) && path.match?(%r{\A/(?!/)[^\s\\\x00-\x1f\x7f]*\z})
  end

  def catalog_navigation_url(url, filters, pages, anchor: nil)
    attributes = Catalog::Filters::FIELDS.to_h { |field| [ field, filters.public_send(field) ] }
    query = attributes.merge(pages).reject { |_key, value| value.empty? }.to_query
    "#{url}?#{query}#{anchor ? "##{anchor}" : ''}"
  end

  def catalog_section_url(filters, status)
    attributes = Catalog::Filters::FIELDS.to_h { |field| [ field, filters.public_send(field) ] }
    catalog_path(attributes.merge(status: status).reject { |_key, value| value.to_s.empty? })
  end
end
