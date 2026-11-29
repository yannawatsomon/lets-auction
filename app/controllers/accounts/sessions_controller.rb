module Accounts
  # Log in and log out.
  #
  # Rules: a wrong password and an unknown email give the same answer, so nobody learns from this
  #   page which emails have an account. Password guessing is limited per IP and per email. After
  #   logging in a person goes back to the page they came from, on this site only; otherwise admins
  #   land on the auction admin page and everyone else on the home page.
  class SessionsController < BaseController
    TOO_MANY = -> { refuse_too_many(new_accounts_session_path) }
    rate_limit to: 10, within: 3.minutes, only: :create, name: "ip", store: RATE_LIMIT_STORE, with: TOO_MANY,
      by: -> { client_ip }
    # Per email too, so changing address doesn't buy more guesses at one account.
    rate_limit to: 10, within: 15.minutes, only: :create, name: "email", store: RATE_LIMIT_STORE, with: TOO_MANY,
      by: -> { params[:email].to_s.strip.downcase.first(254) }

    def new
      # url_from gives nil for anything that points off this site.
      remember_return_path(url_from(params[:return_to].to_s)) if params[:return_to].present?
    end

    def create
      @email = params[:email].to_s
      user = User.authenticate_by(email: @email, password: params[:password].to_s)
      return refuse unless user

      destination = session[:return_to] || after_login_path(user) # read before the session is reset
      start_new_session_for(user)
      redirect_to destination, notice: t(".welcome", name: user.display_name), status: :see_other
    end

    def destroy
      terminate_session
      redirect_to root_path, notice: t(".done"), status: :see_other
    end

    private

    def after_login_path(user) = user.admin? ? admin_bidding_auctions_path : root_path

    def refuse
      flash.now[:alert] = t(".failed")
      render :new, status: :unprocessable_content
    end
  end
end
