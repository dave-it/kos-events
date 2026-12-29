# Erziehungsberechtigte legen Fahrerprofile für ihre Kinder an. Bearbeitet werden sie wie das eigene Profil.
class ChildrenController < ApplicationController
  MAX = 8

  layout "app"
  before_action :require_parent

  def new
    @rider = Rider.new(lastname: current_user.family.first&.lastname)
  end

  def create
    @rider = Rider.new(params.expect(rider: %i[firstname lastname nation birthday female public_profile]))
    @rider.guardian_user = current_user
    @rider.locale = I18n.locale.to_s
    return redirect_to hub_path, alert: t("flash.children.too_many") if current_user.children.count >= MAX

    if params[:guardian_confirmed] != "1"
      @rider.errors.add(:base, :guardian_unconfirmed)
    elsif @rider.save(context: :child)
      session[:rider_id] = @rider.id
      return redirect_to hub_path, notice: t("flash.children.created", name: @rider.firstname)
    end
    render :new, status: :unprocessable_entity
  end

  private
    # Nur Fahrerkonten, deren eigenes Profil (falls vorhanden) volljährig ist.
    def require_parent
      own = current_user.rider
      head :forbidden unless (current_user.rider_role? || current_user.staff_role?) && !(own&.birthday && own.minor?)
    end
end
