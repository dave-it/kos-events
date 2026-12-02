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

class InvitationWelcomeMailerTest < ActionMailer::TestCase
  setup do
    @invitation = invitations(:pending)
    @invitation.rider.update!(locale: "en")
    @event = events(:summer)
  end

  test "Willkommens-Mail mit Einladungslink, Beta-Hinweis und Feedback-Adresse" do
    mail = InvitationMailer.welcome(@invitation, @event)
    assert_equal "It's finally happening: your Ice Cross Austria Hub is ready", mail.subject
    assert_equal [ "info@ice-cross.at" ], mail.reply_to
    assert_equal [ "ben@example.com" ], mail.to

    html = mail.html_part.body.to_s
    text = mail.text_part.body.to_s
    [ html, text ].each do |body|
      assert_includes body, "/invitations/#{@invitation.token}"
      assert_includes body, "beta"
      assert_includes body, "info@ice-cross.at"
      assert_includes body, "because you booked a spot for Summer Race"
      assert_no_match(/start number/i, body)
      assert_no_match(/under 18/, body)
    end
    assert_includes text, "Hi Ben,"
    assert_includes html, "Ice Cross Austria Hub"
  end

  test "enthält die Installationsanleitung für iPhone und Android" do
    mail = InvitationMailer.welcome(@invitation, @event)
    [ mail.html_part.body.to_s, mail.text_part.body.to_s ].each do |body|
      assert_match(/install the app/i, body)
      assert_match(/android/i, body)
      assert_match(/iphone and ipad/i, body)
      assert_includes body, "Safari"
      assert_includes body, "Add to Home Screen"
      assert_includes body, "Chrome"
      assert_includes body, "iOS 16.4"
    end
  end

  test "Junioren bekommen den Hinweis zu den Eltern, Testmails sind gekennzeichnet" do
    mail = InvitationMailer.welcome(@invitation, @event, junior: true, subject_prefix: "[Test]")
    assert mail.subject.start_with?("[Test] It's finally happening")
    assert_includes mail.text_part.body.to_s, "under 18"
    assert_includes mail.html_part.body.to_s, "under 18"
  end

  test "auf Deutsch für Fahrer mit deutscher Sprache" do
    @invitation.rider.update!(locale: "de")
    mail = InvitationMailer.welcome(@invitation.reload, @event)
    assert_match "Endlich geht es los", mail.subject
    assert_includes mail.text_part.body.to_s, "Beta-Phase"
  end
end
