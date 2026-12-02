# Teamleiter laden neue Leute in ihre eigene Gruppe ein (ebenso Admins und Subadmins mit dem Recht "Helfer").
# Bewusst eng: nur die Rolle Helfer und nur diese Gruppe. Bestehende Konten und Einladungen für
# andere Rollen werden nicht verändert.
class ChatInvitationsController < ApplicationController
  layout "app"
  before_action :require_app_user
  before_action :set_room
  rate_limit to: 20, within: 1.hour, only: :create, by: -> { Current.user&.id || request.remote_ip },
             with: -> { redirect_to chat_room_members_path(params[:chat_room_id]), alert: I18n.t("flash.try_again_later") }

  def create
    email = params[:email].to_s.strip.downcase
    return back(alert: :login_closed) unless Rails.configuration.x.login_open
    return back(alert: :invalid_email) unless email.match?(URI::MailTo::EMAIL_REGEXP)
    return back(alert: :has_account) if User.exists?(email_address: email)

    pending = Invitation.pending.where("LOWER(email) = ?", email).order(:id).to_a
    return back(alert: :other_invitation) if pending.any? { |invitation| invitation.role != "helper" }

    invitation = pending.last
    if invitation
      invitation.update!(chat_room_ids: invitation.chat_room_ids | [ @room.id ])
    else
      invitation = Invitation.create!(email: email, role: "helper", locale: "en", chat_room_ids: [ @room.id ], invited_by: current_user)
    end
    InvitationMailer.invite(invitation).deliver_later
    back(notice: :invited, email: email)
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
