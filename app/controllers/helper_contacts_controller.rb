# Kontaktliste der Helfer. Sehen dürfen sie Admins, Subadmins mit dem Recht "Helfer" und Teamleiter.
# Anlegen, ändern, löschen und Einladen dürfen nur Admins und Subadmins mit dem Recht "Helfer".
class HelperContactsController < ApplicationController
  layout :layout_for_role
  before_action :require_contact_access
  before_action :require_manager, except: :index
  before_action :set_contact, only: %i[edit update destroy invite assign unassign]

  def index
    @q = params[:q].to_s.strip
    @category = params[:category].presence
    scope = visible_contacts.includes(:user).search(@q)
    scope = scope.where(category: @category) if @category
    @contacts = scope.ordered
    @categories = visible_contacts.where.not(category: nil).distinct.order(:category).pluck(:category)
    @manager = manager?
    return unless @manager

    @events = Event.order(starts_at: :desc).to_a
    @event = @events.find { |e| e.id == params[:event_id].to_i } || @events.find { |e| e.helper_participations.exists? }
    @participations = @event ? @event.helper_participations.where(helper_contact_id: @contacts.map(&:id)).index_by(&:helper_contact_id) : {}
    load_assignments
  end

  # Weist dem Kontakt eine freie Position des Events zu (Mehrfachbesetzung, z. B. Freitag und Samstag, ist möglich).
  def assign
    event = Event.find(params[:event_id])
    assignment = event.helper_assignments.find_by(id: params[:assignment_id])
    return back_to_list(event, alert: t("flash.helper_contacts.pick_position")) unless assignment
    return back_to_list(event, alert: t("flash.helper_contacts.position_taken")) if assignment.helper_contact_id

    assignment.update!(helper_contact: @contact)
    back_to_list(event, notice: t("flash.helper_contacts.assigned", name: @contact.name, position: assignment.helper_position.title))
  end

  def unassign
    assignment = @contact.assignments.find(params[:assignment_id])
    assignment.update!(helper_contact: nil)
    back_to_list(assignment.event, notice: t("flash.helper_contacts.unassigned", name: @contact.name, position: assignment.helper_position.title))
  end

  def new
    @contact = HelperContact.new
  end

  def create
    @contact = HelperContact.new(contact_params)
    if @contact.save
      HelperContact.link_accounts!(HelperContact.where(id: @contact.id, user_id: nil).where.not(email: nil))
      redirect_to helper_contacts_path, notice: t("flash.helper_contacts.created")
    else
      render :new, status: :unprocessable_entity
    end
  end

  def edit
  end

  def update
    if @contact.update(contact_params)
      redirect_to helper_contacts_path, notice: t("flash.helper_contacts.saved")
    else
      render :edit, status: :unprocessable_entity
    end
  end

  def destroy
    @contact.destroy!
    redirect_to helper_contacts_path, notice: t("flash.helper_contacts.deleted"), status: :see_other
  end

  # Lädt den Kontakt als Helfer ein (nur mit E-Mail-Adresse und ohne Konto).
  def invite
    return redirect_to helper_contacts_path, alert: t("flash.helper_contacts.no_email") if @contact.email.blank?
    return redirect_to helper_contacts_path, alert: t("flash.helper_contacts.has_account") if @contact.account? || User.exists?(email_address: @contact.email)
    return redirect_to helper_contacts_path, alert: t("flash.riders.login_closed") unless Rails.configuration.x.login_open

    Invitation.where(email: @contact.email, accepted_at: nil).update_all(expires_at: Time.current)
    invitation = Invitation.create!(email: @contact.email, role: "helper", locale: "en", invited_by: current_user)
    InvitationMailer.invite(invitation).deliver_later
    redirect_to helper_contacts_path, notice: t("flash.helper_contacts.invited", name: @contact.name)
  end

  private
    # Positionen des Events: je Kontakt die eigenen, dazu die noch freien zur Auswahl.
    def load_assignments
      @assignments_by_contact = {}
      @free_assignments = []
      return unless @event

      all = @event.helper_assignments.includes(helper_position: :area).to_a
      @assignments_by_contact = all.select(&:helper_contact_id).group_by(&:helper_contact_id)
      @free_assignments = all.reject(&:helper_contact_id)
                             .sort_by { |a| [ a.helper_position.area.position, a.helper_position.area.name, a.helper_position.position, a.id ] }
                             .group_by { |a| a.helper_position.area.name }
    end

    def back_to_list(event, **flash)
      redirect_to helper_contacts_path(event_id: event.id, q: params[:q].presence, category: params[:category].presence), status: :see_other, **flash
    end

    # Admins und Subadmins mit dem Recht "Helfer" sehen alle. Teamleiter nur ihren Bereich: die Kontakte der
    # Kategorie ihrer Gruppe und die Mitglieder der Gruppen, die sie leiten.
    def visible_contacts
      return HelperContact.all if manager?

      led = ChatRoom.where(id: current_user.chat_memberships.where(lead: true).select(:chat_room_id))
      HelperContact.where(category: led.filter_map(&:contact_category))
                   .or(HelperContact.where(user_id: ChatMembership.where(chat_room_id: led.map(&:id)).select(:user_id)))
    end

    def layout_for_role = current_user&.team? ? "admin" : "app"

    def manager? = current_user.can?(:helpers)

    def require_contact_access
      head :forbidden unless current_user&.can_view_helper_contacts?
    end

    def require_manager
      head :forbidden unless manager?
    end

    def set_contact = @contact = HelperContact.find(params[:id])

    def contact_params
      params.expect(helper_contact: %i[title first_name last_name phone email category own_crampons crampon_size notes needs_review])
    end
end
