module Accounts
  # Base for the sign-up and login pages (docs/decision/auth.md): the accounts layout, Thai text
  # from config/locales/accounts.th.yml, and no sign-up or second login while logged in.
  # The subclasses limit how often their forms may be sent.
  class BaseController < ApplicationController
    # Counts attempts in this process's memory: the site runs one Puma process, and a restart
    # forgets them. Move it to the shared cache when there is more than one.
    RATE_LIMIT_STORE = ActiveSupport::Cache::MemoryStore.new

    layout "accounts"
    around_action :in_thai
    before_action :send_logged_in_user_away, unless: -> { action_name == "destroy" }

    private

    def in_thai(&) = I18n.with_locale(:th, &)

    def send_logged_in_user_away
      redirect_to root_path, status: :see_other if current_user
    end

    def refuse_too_many(form_path)
      redirect_to form_path, alert: t("accounts.too_many"), status: :see_other
    end
  end
end
