require "test_helper"

class InvitationMailerTest < ActionMailer::TestCase
  test "enthält Einladungslink" do
    invitation = invitations(:pending)
    mail = InvitationMailer.invite(invitation)
    assert_equal [ "ben@example.com" ], mail.to
    assert_match "/invitations/#{invitation.token}", mail.text_part.body.to_s
  end

  test "Mail trägt Name und Aufmachung des Ice Cross Austria Hub" do
    mail = InvitationMailer.invite(invitations(:pending))
    html = mail.html_part.body.to_s
    text = mail.text_part.body.to_s

    assert_includes html, "Ice Cross Austria Hub"
    assert_includes html, "landing/logo-white"
    assert_includes html, "#d6202b"
    assert_match %r{<a href="[^"]*/invitations/#{invitations(:pending).token}"}, html
    assert_match %r{href="http://example.com/impressum"}, html
    assert_match %r{href="http://example.com/datenschutz"}, html
    assert_includes text, "ICE CROSS AUSTRIA HUB"
    assert_match "/datenschutz", text
  end

  test "Einladungen ohne gewählte Sprache gehen auf Englisch hinaus" do
    invitation = Invitation.create!(email: "helper@example.com", role: "helper", invited_by: users(:staff))
    mail = InvitationMailer.invite(invitation)

    assert_equal "en", invitation.locale
    assert_equal "Invitation to the Ice Cross Austria Hub as a volunteer", mail.subject
    assert_match "Hello,", mail.text_part.body.to_s
  end

  test "Passwort-Mail nutzt dieselbe Aufmachung" do
    mail = PasswordsMailer.reset(users(:staff))
    assert_includes mail.html_part.body.to_s, "Ice Cross Austria Hub"
    assert_match %r{<a href="[^"]*/passwords/[^/"]+/edit"}, mail.html_part.body.to_s
    assert_match "/passwords/", mail.text_part.body.to_s
  end
end
