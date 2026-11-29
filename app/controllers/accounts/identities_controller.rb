module Accounts
  # The mock identity step (docs/specs/2026-11-29-rights-and-item-review-design.md): a name and a
  # Thai mobile number, verified on saving.
  #
  # Connects: User#verify_identity holds the rules. Success leads to the rights page.
  # Rules: only the logged-in account is changed, and only its name and phone come from the form.
  class IdentitiesController < MemberBaseController
    before_action :refuse_admin_writes, only: :update

    def show
      @user = current_user
    end

    def update
      @user = current_user
      answers = params.expect(identity: %i[full_name phone])
      unless @user.verify_identity(full_name: answers[:full_name], phone: answers[:phone])
        return render(:show, status: :unprocessable_content)
      end

      redirect_to accounts_rights_path, notice: t(".done"), status: :see_other
    end
  end
end
