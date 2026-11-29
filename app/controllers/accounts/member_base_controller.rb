module Accounts
  # Base for the pages about the logged-in account (identity, rights): the accounts layout, Thai
  # text from config/locales/accounts.th.yml and a login. The sign-up and login pages use
  # BaseController instead, which sends logged-in people away.
  class MemberBaseController < ApplicationController
    layout "accounts"
    around_action :in_thai
    before_action :require_login

    private

    def in_thai(&) = I18n.with_locale(:th, &)

    # Admin accounts hold no rights, so they have nothing to verify or ask for: their writes
    # answer 404, as a missing right does under /selling.
    def refuse_admin_writes
      head :not_found if current_user.admin?
    end
  end
end
