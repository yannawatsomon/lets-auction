module Accounts
  # Sign-up: anyone may make an account, and is logged in with it.
  #
  # Rules: only email, display name and password come from the form. Rights and `admin` are never
  #   taken from a request; people grant them (ai/knowledge/accounts.md). Sign-ups are limited per IP.
  class RegistrationsController < BaseController
    rate_limit to: 10, within: 1.hour, only: :create, store: RATE_LIMIT_STORE, by: -> { client_ip },
      with: -> { refuse_too_many(new_accounts_registration_path) }

    def new
      @user = User.new
    end

    def create
      @user = User.new(params.expect(user: %i[email display_name password password_confirmation]))
      return render(:new, status: :unprocessable_content) unless save_account

      start_new_session_for(@user)
      redirect_to root_path, notice: t(".welcome"), status: :see_other
    end

    private

    # A double submit can pass validation twice; the unique index then refuses the second one. The
    # savepoint keeps the request's database connection usable after that.
    def save_account
      User.transaction(requires_new: true) { @user.save }
    rescue ActiveRecord::RecordNotUnique
      @user.errors.add(:email, :taken)
      false
    end
  end
end
