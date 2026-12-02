# Teamleiter laden neue Leute in ihre eigene Gruppe ein (ebenso Admins und Subadmins mit dem Recht "Helfer").
class ChatInvitationsController < ApplicationController
  layout "app"
  before_action :require_app_user
  before_action :set_room
  rate_limit to: 20, within: 1.hour, only: :create, by: -> { Current.user&.id || request.remote_ip },
             with: -> { redirect_to chat_room_members_path(params[:chat_room_id]), alert: I18n.t("flash.try_again_later") }

  def create
    email = params[:email].to_s.strip.downcase
    result = GroupInvitation.call(room: @room, email: email, by: current_user)
    result == :invited ? back(notice: :invited, email: email) : back(alert: result)
  end

  # Offene Einladung zurückziehen (z. B. Tippfehler in der Adresse).
  def destroy
    invitation = Invitation.pending.where(role: "helper").find(params[:id])
    return head :forbidden unless invitation.withdrawable_in?(@room, by: current_user)

    invitation.update_columns(expires_at: Time.current)
    back(notice: :withdrawn, email: invitation.email)
  end

  private
    def set_room
      @room = ChatRoom.readable_by(current_user).find(params[:chat_room_id])
      head :forbidden unless @room.invitable_by?(current_user)
    end

    def back(notice: nil, alert: nil, **options)
      flash_options = notice ? { notice: t("flash.chat_invitations.#{notice}", **options) } : { alert: t("flash.chat_invitations.#{alert}", **options) }
      redirect_to chat_room_members_path(@room), status: :see_other, **flash_options
    end
end
