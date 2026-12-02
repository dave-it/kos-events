# Mitglieder einer Gruppe verwalten: für Teamleiter der Gruppe und Organisatoren mit Chat-Recht.
# Teamleiter ernennen oder entfernen nur Admins im Team-Bereich.
class ChatMembersController < ApplicationController
  layout "app"
  before_action :require_app_user
  before_action :set_room

  def show
    @candidates = candidates
    @member_ids = @room.member_ids
    @can_invite = @room.invitable_by?(current_user) && Rails.configuration.x.login_open
    if @room.manages_contacts?(current_user)
      @team_contacts = @room.team_contacts.includes(:user).ordered.to_a
      @invited_emails = Invitation.pending.where(role: "helper").pluck(:email).map(&:downcase).to_set
    end
    @invitations = @can_invite ? Invitation.pending.where(role: "helper").where("? = ANY(chat_room_ids)", @room.id).order(:created_at) : []
  end

  def update
    wanted = candidates.where(id: Array(params[:member_ids]).compact_blank).pluck(:id)
    keep = @room.lead_user_ids # Teamleiter bleiben Mitglied
    @room.memberships.where.not(user_id: wanted + keep).delete_all
    (wanted - @room.member_ids).each { |user_id| @room.memberships.create!(user_id: user_id) }
    redirect_to chat_room_members_path(@room), notice: t("flash.chat_members.saved")
  end

  private
    def set_room
      @room = ChatRoom.readable_by(current_user).find(params[:chat_room_id])
      head :forbidden unless @room.restricted? && (@room.led_by?(current_user) || current_user.can?(:chat))
    end

    # Konten, die dem Kanal angehören können: die Rollen der Zielgruppe, ohne das Team.
    # Bei Gruppen mit verbundener Kategorie sehen Teamleiter nur ihren Bereich (Mitglieder und Konten
    # der Kontakte dieser Kategorie), nicht alle Konten.
    def candidates
      scope = User.where(role: @room.audience - %w[staff subadmin])
      if @room.contact_category && !current_user.can?(:chat) && !current_user.can?(:helpers)
        scope = scope.where(id: @room.memberships.select(:user_id))
                     .or(scope.where(id: @room.team_contacts.where.not(user_id: nil).select(:user_id)))
      end
      scope.order(:email_address)
    end
end
