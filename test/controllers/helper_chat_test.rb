require "test_helper"

class HelperChatTest < ActionDispatch::IntegrationTest
  setup do
    @helper = users(:helper)
    sign_in_as @helper
    cookies[:locale] = "de"
  end

  test "Helfer-Startseite im App-Layout mit Ankündigungen und eigenen Kanälen" do
    chat_rooms(:helper_news).messages.create!(user: users(:staff), body: "Treffpunkt 7 Uhr am Start")
    get guest_path
    assert_response :success
    assert_select "nav[aria-label] a[href=?]", chat_rooms_path
    assert_select "nav[aria-label] a[href=?]", info_path, count: 0
    assert_select "body", /Treffpunkt 7 Uhr am Start/
    assert_select "a[href=?]", chat_room_path(chat_rooms(:helpers))
    assert_select "a[href=?]", chat_room_path(chat_rooms(:riders)), count: 0
    assert_select "a[href=?]", chat_room_path(chat_rooms(:video)), count: 0
  end

  test "Besucher behalten die schlichte Seite und haben keinen Chat" do
    sign_out
    sign_in_as users(:visitor)
    get guest_path
    assert_response :success
    assert_select "nav[aria-label] a[href=?]", chat_rooms_path, count: 0
    get chat_rooms_path
    assert_response :forbidden
  end

  test "Kanalliste und Schreiben für Helfer" do
    get chat_rooms_path
    assert_response :success
    assert_select "a", /Helfer-Ankündigungen/
    assert_select "a", text: /Fahrer-Chat/, count: 0

    assert_difference "ChatMessage.count", 1 do
      post chat_room_messages_path(chat_rooms(:helpers)), params: { chat_message: { body: "Wer hat noch einen Platz im Auto?" } }, as: :turbo_stream
    end
    assert_response :success
  end

  test "In Helfer-Ankündigungen schreiben nur Organisatoren" do
    get chat_room_path(chat_rooms(:helper_news))
    assert_select "textarea", 0
    assert_no_difference "ChatMessage.count" do
      post chat_room_messages_path(chat_rooms(:helper_news)), params: { chat_message: { body: "x" } }
    end
    assert_response :forbidden

    sign_out
    sign_in_as users(:staff)
    assert_difference "ChatMessage.count", 1 do
      post chat_room_messages_path(chat_rooms(:helper_news)), params: { chat_message: { body: "Briefing 8 Uhr" } }, as: :turbo_stream
    end
  end

  test "Gruppenkanal sehen nur Mitglieder" do
    get chat_room_path(chat_rooms(:video))
    assert_response :not_found
    post chat_room_messages_path(chat_rooms(:video)), params: { chat_message: { body: "x" } }
    assert_response :not_found

    chat_rooms(:video).memberships.create!(user: @helper)
    get chat_rooms_path
    assert_select "a", /Videoteam/
    assert_difference "ChatMessage.count", 1 do
      post chat_room_messages_path(chat_rooms(:video)), params: { chat_message: { body: "Kamera 2 ist geladen" } }, as: :turbo_stream
    end
  end

  test "Organisatoren sehen jeden Gruppenkanal, Fahrer keinen Helfer-Kanal" do
    sign_out
    sign_in_as users(:staff)
    get chat_room_path(chat_rooms(:video))
    assert_response :success

    sign_out
    sign_in_as users(:rider_user)
    get chat_room_path(chat_rooms(:helper_news))
    assert_response :not_found
  end

  test "Helfer können Benachrichtigungen einstellen" do
    get notification_settings_path
    assert_response :success
  end

  test "ChatRoom.readable_by und readable_by? stimmen überein" do
    other = User.create!(email_address: "helfer2@example.com", password: "password123", role: "helper")
    chat_rooms(:video).memberships.create!(user: @helper)

    assert_includes ChatRoom.readable_by(@helper), chat_rooms(:video)
    assert_not_includes ChatRoom.readable_by(other), chat_rooms(:video)
    assert chat_rooms(:video).readable_by?(@helper)
    assert_not chat_rooms(:video).readable_by?(other)
    assert_includes ChatRoom.readable_by(other), chat_rooms(:helpers)
  end

  test "Benachrichtigungen gehen nur an Mitglieder des Gruppenkanals" do
    member = @helper
    outsider = User.create!(email_address: "helfer2@example.com", password: "password123", role: "helper")
    chat_rooms(:video).memberships.create!(user: member)
    message = chat_rooms(:video).messages.create!(user: users(:staff), body: "Neues Material")

    recipients = ChatNotificationJob.new.send(:recipients, chat_rooms(:video), message)
    assert_includes recipients, member
    assert_not_includes recipients, outsider
  end
end
