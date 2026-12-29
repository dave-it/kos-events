class ApplicationController < ActionController::Base
  include Authentication
  include Localization
  # Only allow modern browsers supporting webp images, web push, badges, import maps, CSS nesting, and CSS :has.
  allow_browser versions: :modern

  # Changes to the importmap will invalidate the etag for HTML responses
  stale_when_importmap_changes

  helper_method :current_user, :acting_rider, :for_rider

  # Nicht vorhandene Inhalte zeigen die "Umbau"-Seite statt einer nackten Fehlermeldung.
  rescue_from ActiveRecord::RecordNotFound, with: :render_under_construction

  private
    def render_under_construction
      return head :not_found unless request.format.html?

      resume_session
      # Nach einem rescue_from ist die Sprachwahl des Requests schon zurückgesetzt.
      I18n.with_locale(requested_locale || I18n.default_locale) do
        render "shared/under_construction", layout: "public", status: :not_found, formats: :html
      end
    end

    def current_user = Current.user

    # Nur Admins (nicht Subadmins).
    def require_staff
      head :forbidden unless current_user&.staff_role?
    end

    # Admin oder Subadmin: Zugang zum Team-Bereich.
    def require_team
      head :forbidden unless current_user&.team?
    end

    def require_guest
      head :forbidden unless current_user&.visitor_role? || current_user&.helper_role?
    end

    def require_member
      head :forbidden unless current_user&.member?
    end

    # Layout für Seiten, die öffentlich sind und eingeloggt in der App erscheinen.
    def public_or_app_layout = current_user&.app_user? || current_user&.family.present? ? "app" : "public"

    # Chat und Benachrichtigungen: Mitglieder und Helfer.
    def require_app_user
      head :forbidden unless current_user&.app_user?
    end

    def require_rider
      # Auch ein Team-Konto mit Fahrerprofil (z. B. zum Testen) kommt ins Fahrerlager.
      return head :forbidden unless current_user && (current_user.rider_role? || current_user.staff_role?)
      return if current_user.family.any?

      current_user.rider_role? ? redirect_to(new_child_path) : head(:forbidden)
    end

    # ?for= nur mitgeben, wenn es überhaupt etwas zu wählen gibt.
    def for_rider(rider) = (rider.id if current_user.family.size > 1)

    # Für wen gerade gebucht oder geschaut wird: eigenes Profil oder eines der Kinder (?for=ID).
    def acting_rider
      family = current_user&.family.to_a
      chosen = family.find { |r| r.id == (params[:for].presence || session[:rider_id]).to_i }
      session[:rider_id] = chosen.id if chosen && params[:for].present?
      chosen || family.first
    end
end
