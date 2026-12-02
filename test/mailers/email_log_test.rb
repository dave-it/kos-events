require "test_helper"

class EmailLogTest < ActionMailer::TestCase
  test "jeder Versand wird protokolliert, ohne Inhalt" do
    invitation = invitations(:pending)
    assert_difference "EmailLog.count", 1 do
      InvitationMailer.invite(invitation).deliver_now
    end
    log = EmailLog.last
    assert_equal [ "ben@example.com", "invitation#invite", "sent" ], [ log.recipient, log.kind, log.status ]
    assert log.subject.present?
    assert log.message_id.present?
    assert_not_includes log.attributes.values.join(" "), invitation.token
    assert_not EmailLog.column_names.include?("body")
  end

  test "Willkommens- und Passwort-Mail haben ihre eigene Art" do
    InvitationMailer.welcome(invitations(:pending), events(:summer)).deliver_now
    PasswordsMailer.reset(users(:staff)).deliver_now
    assert_equal [ "invitation#welcome", "passwords#reset" ], EmailLog.order(:id).pluck(:kind)
  end

  test "ein gescheiterter Versand steht mit Fehler im Protokoll und der Fehler bleibt bestehen" do
    mail = InvitationMailer.invite(invitations(:pending))
    mail.message.singleton_class.define_method(:deliver) { raise IOError, "Mailserver weg" }

    assert_raises(IOError) { mail.deliver_now }
    log = EmailLog.last
    assert log.failed?
    assert_match "Mailserver weg", log.error
  end

  test "ein Fehler beim Protokollieren stört den Versand nicht" do
    EmailLog.define_singleton_method(:create!) { |*| raise ActiveRecord::StatementInvalid, "kaputt" }
    assert_emails(1) { InvitationMailer.invite(invitations(:pending)).deliver_now }
  ensure
    EmailLog.singleton_class.remove_method(:create!)
  end

  test "Einträge werden nach 12 Monaten gelöscht" do
    old = EmailLog.create!(recipient: "a@example.com", kind: "x#y", created_at: 13.months.ago)
    recent = EmailLog.create!(recipient: "b@example.com", kind: "x#y", created_at: 11.months.ago)
    DataRetentionJob.perform_now
    assert_not EmailLog.exists?(old.id)
    assert EmailLog.exists?(recent.id)
  end
end
