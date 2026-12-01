module Admin
  # Gemeinsame Grundlage der Verwaltung: Admins und Subadmins, mit breitem Layout.
  # Welche Bereiche ein Subadmin sieht, bestimmen seine Rechte (User::PERMISSIONS):
  #   require_permission :lineup, only: :show   # eines der Rechte genügt
  class BaseController < ApplicationController
    layout "admin"
    before_action :require_team

    def self.require_permission(*permissions, **options)
      before_action(**options) { head :forbidden unless permissions.any? { |permission| current_user.can?(permission) } }
    end
  end
end
