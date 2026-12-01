require "test_helper"

class NotificationMailerTest < ActionMailer::TestCase
  test "Mail zeigt Nachricht, Kanal und Link in der Sprache des Fahrers" do
    message = chat_rooms(:riders).messages.create!(user: users(:staff), body: "Training ist um 9 Uhr")
    mail = NotificationMailer.chat_message(users(:rider_user), message)

    assert_equal [ "anna@example.com" ], mail.to
    assert_equal "Neue Nachricht in Fahrer-Chat", mail.subject
    html = mail.html_part.body.to_s
    assert_includes html, "Training ist um 9 Uhr"
    assert_includes html, "Ice Cross Austria Hub"
    assert_match %r{href="http://example.com/chat/#{chat_rooms(:riders).id}"}, html
    assert_match %r{href="http://example.com/notifications"}, html
    assert_match "/notifications", mail.text_part.body.to_s
  end

  test "Englisch für Fahrer mit englischem Profil" do
    riders(:anna).update!(locale: "en")
    message = chat_rooms(:riders).messages.create!(user: users(:staff), body: "Hello")
    mail = NotificationMailer.chat_message(users(:rider_user).reload, message)

    assert_equal "New message in Rider chat", mail.subject
  end
end
