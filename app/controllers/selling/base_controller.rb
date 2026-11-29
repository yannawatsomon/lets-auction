module Selling
  # Base for the seller pages (docs/decision/product-onboarding.md): the selling layout, Thai text
  # from config/locales/selling.th.yml, and a login for everything.
  class BaseController < ApplicationController
    layout "selling"
    around_action :in_thai
    before_action :require_login

    private

    def in_thai(&) = I18n.with_locale(:th, &)
  end
end
