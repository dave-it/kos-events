class InvitationMailer < ApplicationMailer
  # Willkommensnachricht an gebuchte Fahrer mit dem Einladungslink zum Ice Cross Austria Hub.
  def welcome(invitation, event, junior: false, subject_prefix: nil)
    @invitation = invitation
    @rider = invitation.rider
    @event = event
    @junior = junior

    I18n.with_locale(invitation.language) do
      mail to: invitation.email, reply_to: FEEDBACK, subject: [ subject_prefix, t(".subject") ].compact.join(" ")
    end
  end

  def invite(invitation)
    @invitation = invitation
    @rider = invitation.rider
    @suffix = invitation.role == "rider" ? "" : "_#{invitation.role}"

    # Sprache des Eingeladenen verwenden, nicht die des einladenden Teams.
    I18n.with_locale(invitation.language) do
      mail to: invitation.email, subject: t(".subject#{@suffix}")
    end
  end
end
