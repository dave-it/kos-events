# Lädt eine Person als Helfer in eine Gruppe ein (durch Teamleiter oder Konten mit dem Recht "Helfer").
# Bewusst eng: nur die Rolle Helfer und diese Gruppe. Bestehende Konten und Einladungen für andere
# Rollen bleiben unverändert. Liefert :invited oder den Grund, warum nichts verschickt wurde.
class GroupInvitation
  def self.call(room:, email:, by:)
    email = email.to_s.strip.downcase
    return :login_closed unless Rails.configuration.x.login_open
    return :invalid_email unless email.match?(URI::MailTo::EMAIL_REGEXP)
    return :has_account if User.exists?(email_address: email)

    pending = Invitation.pending.where("LOWER(email) = ?", email).order(:id).to_a
    return :other_invitation if pending.any? { |invitation| invitation.role != "helper" }

    invitation = pending.last
    if invitation
      invitation.update!(chat_room_ids: invitation.chat_room_ids | [ room.id ])
    else
      invitation = Invitation.create!(email: email, role: "helper", locale: "en", chat_room_ids: [ room.id ], invited_by: by)
    end
    InvitationMailer.invite(invitation).deliver_later
    :invited
  end
end
