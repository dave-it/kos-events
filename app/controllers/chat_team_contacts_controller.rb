# Die Helfer-Kontakte einer Gruppe, die zu einer Kontaktkategorie gehört (z. B. Streaming):
# Teamleiter erfassen neue Personen, laden sie ein und entfernen sie wieder aus dem Bereich.
# Entfernen löscht weder Kontaktdaten noch Konto.
class ChatTeamContactsController < ApplicationController
  layout "app"
  before_action :require_app_user
  before_action :set_room
  before_action :set_contact, only: %i[destroy invite]
  rate_limit to: 20, within: 1.hour, only: %i[create invite], by: -> { Current.user&.id || request.remote_ip },
             with: -> { redirect_to chat_room_members_path(params[:chat_room_id]), alert: I18n.t("flash.try_again_later") }

  def create
    attributes = params.expect(contact: %i[first_name last_name email phone])
    email = attributes[:email].to_s.strip.downcase.presence
    contact = email && HelperContact.find_by(email: email)

    if contact
      # Schon in der Liste: nur übernehmen, wenn noch keiner anderen Kategorie zugeordnet.
      return back(alert: :other_category) if contact.category.present? && contact.category != @room.contact_category

      contact.update!(category: @room.contact_category)
    else
      contact = HelperContact.new(attributes.merge(category: @room.contact_category))
      return back(alert: contact.errors.full_messages.to_sentence) unless contact.save
    end

    add_account(contact)
    back(notice: :added, name: contact.name)
  end

  def invite
    return back(alert: :no_email) if @contact.email.blank?

    result = GroupInvitation.call(room: @room, email: @contact.email, by: current_user)
    result == :invited ? back(notice: :invited, name: @contact.name) : back(alert: result)
  end

  def destroy
    user = @contact.user || (@contact.email && User.find_by(email_address: @contact.email))
    return back(alert: :lead) if user && @room.led_by?(user)

    HelperContact.transaction do
      @contact.update!(category: nil)
      @room.memberships.where(user_id: user.id).delete_all if user
      drop_invitations(@contact.email) if @contact.email
    end
    back(notice: :removed, name: @contact.name)
  end

  private
    def set_room
      @room = ChatRoom.readable_by(current_user).find(params[:chat_room_id])
      head :forbidden unless @room.manages_contacts?(current_user)
    end

    # Nur Kontakte der eigenen Kategorie sind erreichbar.
    def set_contact = @contact = @room.team_contacts.find(params[:id])

    # Gibt es zur Adresse schon ein Helfer-Konto, wird es verknüpft und gleich Mitglied der Gruppe.
    def add_account(contact)
      return unless contact.email

      HelperContact.link_accounts!(HelperContact.where(id: contact.id, user_id: nil))
      user = User.find_by(email_address: contact.email)
      @room.memberships.find_or_create_by!(user_id: user.id) if user&.helper_role?
    end

    # Offene Einladungen verlieren diese Gruppe; war es die einzige, werden sie ungültig.
    def drop_invitations(email)
      Invitation.pending.where(role: "helper").where("LOWER(email) = ?", email).find_each do |invitation|
        next unless invitation.chat_room_ids.include?(@room.id)

        remaining = invitation.chat_room_ids - [ @room.id ]
        invitation.update_columns(chat_room_ids: remaining, lead_chat_room_ids: invitation.lead_chat_room_ids - [ @room.id ],
                                  expires_at: (remaining.empty? ? Time.current : invitation.expires_at))
      end
    end

    def back(notice: nil, alert: nil, **options)
      flash_options =
        if notice then { notice: t("flash.chat_team_contacts.#{notice}", **options) }
        elsif alert.is_a?(Symbol) then { alert: t("flash.chat_team_contacts.#{alert}", default: :"flash.chat_invitations.#{alert}") }
        else { alert: alert }
        end
      redirect_to chat_room_members_path(@room), status: :see_other, **flash_options
    end
end
