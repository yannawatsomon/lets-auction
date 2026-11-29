module Selling
  # A seller's own items under /selling: list, create, edit, resubmit and withdraw
  # (docs/decision/product-onboarding.md).
  #
  # Connects: Item through current_user.items; User#selling_right?. The list and the edit page show
  #   the note of the admin's latest review (Selling::ItemReviews).
  # Rules: anyone logged in sees their own list; every change needs the selling right and answers
  #   404 without it. Another seller's item looks like one that doesn't exist. Only the fields in
  #   item_attributes can be set: the seller and the status never come from a form.
  class ItemsController < BaseController
    PER_PAGE = 20

    before_action :require_selling_right, except: :index
    before_action :set_item, only: %i[edit update destroy resubmit]

    rescue_from(Item::NotEditable) { refuse("not_editable") }
    rescue_from(Item::InvalidTransition) { refuse("not_now") }

    def index
      @status = params[:status].presence_in(Item::STATUSES)
      @page = params[:page].to_i.clamp(1, 10_000)
      # id breaks ties: PostgreSQL returns equal sort keys in any order, so pages could repeat rows.
      rows = current_user.items.includes(:reviews).order(created_at: :desc, id: :desc)
      rows = rows.where(status: @status) if @status
      rows = rows.limit(PER_PAGE + 1).offset((@page - 1) * PER_PAGE).to_a
      @next_page = rows.size > PER_PAGE
      @items = rows.first(PER_PAGE)
    end

    def new
      @item = Item.new
      @price = ""
    end

    def create
      @item = current_user.items.new(item_attributes)
      if @item.save
        redirect_to selling_root_path, notice: t("selling.items.created", title: @item.title), status: :see_other
      else
        render :new, status: :unprocessable_content
      end
    end

    def edit
      raise Item::NotEditable unless @item.editable?

      @price = Baht.format(@item.min_price_cents)
    end

    # revise! judges the item under a row lock, so an approval that landed meanwhile wins.
    def update
      @item.revise!(item_attributes)
      redirect_to selling_root_path, notice: t("selling.items.updated", title: @item.title), status: :see_other
    rescue ActiveRecord::RecordInvalid
      render :edit, status: :unprocessable_content
    end

    # Withdraw: allowed until the item is in an auction. The row stays.
    def destroy
      @item.transition!(:withdrawn)
      redirect_to selling_root_path, notice: t("selling.items.withdrawn", title: @item.title), status: :see_other
    end

    # After the seller fixes what the admin asked for, the item goes back for review.
    def resubmit
      @item.transition!(:pending_review)
      redirect_to selling_root_path, notice: t("selling.items.resubmitted", title: @item.title), status: :see_other
    end

    private

    def require_selling_right
      head :not_found unless current_user.selling_right?
    end

    def set_item
      @item = current_user.items.find_by(id: params[:id])
      head :not_found unless @item
    end

    # The price is typed in baht and kept as satang. Text that is not an amount becomes nil, so
    # the item refuses it ("+5" must not be read as 5 satang); @price keeps it for the form.
    def item_attributes
      values = params.expect(item: %i[title category description price contact_channel])
      @price = values[:price].to_s
      values.except(:price).to_h.symbolize_keys.merge(min_price_cents: Baht.parse(@price))
    end

    # Used by rescue_from, which runs outside the :th locale of the request.
    def refuse(reason)
      redirect_to selling_root_path, alert: t("selling.items.#{reason}", locale: :th), status: :see_other
    end
  end
end
