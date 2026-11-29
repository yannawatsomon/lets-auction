# View helpers of the seller pages (/selling).
module SellingHelper
  def selling_status_label(status) = t("selling.statuses.#{status}", locale: :th)

  def selling_status_chip(item) = tag.span(selling_status_label(item.status), class: [ "chip", "selling-chip--#{item.status}" ])
end
