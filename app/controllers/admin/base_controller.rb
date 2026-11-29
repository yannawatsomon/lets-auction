module Admin
  # Base for every admin page (/admin/<module>, docs/decision/project-structure.md): the shared
  # admin layout with its menu.
  #
  # Rules: anyone who isn't an admin gets 404, so the admin pages can't be told from missing ones.
  #   No locale is set here: each module keeps its own.
  class BaseController < ApplicationController
    layout "admin"
    before_action :require_admin

    private

    def require_admin
      head :not_found unless current_user&.admin?
    end
  end
end
