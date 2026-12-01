# Vorschau unter http://localhost:3000/rails/mailers/invitation_mailer
class InvitationMailerPreview < ActionMailer::Preview
  def invite
    InvitationMailer.invite(sample_invitation)
  end

  def invite_german
    InvitationMailer.invite(sample_invitation(locale: "de"))
  end

  private
    def sample_invitation(locale: "en")
      rider = Rider.new(firstname: "Ben", lastname: "Beispiel", locale: locale)
      Invitation.new(email: "ben@example.com", role: "rider", rider: rider, token: "vorschau-token",
                     locale: locale, expires_at: 14.days.from_now)
    end
end
