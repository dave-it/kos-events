require "test_helper"

class TeamLeadTest < ActionDispatch::IntegrationTest
  setup do
    cookies[:locale] = "en"
    @lead = users(:helper)
    @other = User.create!(email_address: "helfer2@example.com", password: "password123", role: "helper")
    @video = chat_rooms(:video)
    @video.memberships.create!(user: @lead, lead: true)
    @video.memberships.create!(user: @other)
  end

  test "Teamleiter schreibt in einem Orga-Kanal seiner Gruppe, andere nicht" do
    @video.update!(organizers_only: true)
    assert @video.writable_by?(@lead)
    assert_not @video.writable_by?(@other)
    assert_not chat_rooms(:helper_news).writable_by?(@lead), "nur in der eigenen Gruppe"

    sign_in_as @lead
    assert_difference "ChatMessage.count", 1 do
      post chat_room_messages_path(@video), params: { chat_message: { body: "Aufbau um 7" } }, as: :turbo_stream
    end
    sign_out
    sign_in_as @other
    assert_no_difference "ChatMessage.count" do
      post chat_room_messages_path(@video), params: { chat_message: { body: "x" } }
    end
    assert_response :forbidden
  end

  test "Teamleiter löscht Nachrichten in seiner Gruppe, sonst nirgends" do
    message = @video.messages.create!(user: @other, body: "falsch")
    elsewhere = chat_rooms(:helpers).messages.create!(user: @other, body: "andere Gruppe")
    sign_in_as @lead

    assert_difference "ChatMessage.count", -1 do
      delete chat_room_message_path(@video, message), as: :turbo_stream
    end
    assert_no_difference "ChatMessage.count" do
      delete chat_room_message_path(chat_rooms(:helpers), elsewhere)
    end
    assert_response :forbidden
  end

  test "Teamleiter erkennt man am Namen im Chat" do
    @video.messages.create!(user: @lead, body: "Kameras bereit")
    @video.messages.create!(user: @other, body: "Gut")
    sign_in_as @lead
    get chat_room_path(@video)
    assert_response :success
    assert_select ".chat-author", /Helfer\s+Team lead/
    assert_select "a[href=?]", chat_room_members_path(@video), text: "Members"
  end

  test "Mitglieder der Gruppe verwalten" do
    newcomer = User.create!(email_address: "helfer3@example.com", password: "password123", role: "helper")
    sign_in_as @lead

    get chat_room_members_path(@video)
    assert_response :success
    assert_select "input[type=checkbox][value=?]", newcomer.id.to_s
    assert_select "input[type=checkbox][value=?]", users(:rider_user).id.to_s, count: 0
    assert_select "input[type=checkbox][value=?]", users(:staff).id.to_s, count: 0

    patch chat_room_members_path(@video), params: { member_ids: [ "", @other.id, newcomer.id ] }
    assert_redirected_to chat_room_members_path(@video)
    assert_equal [ @lead.id, @other.id, newcomer.id ].sort, @video.reload.member_ids.sort

    patch chat_room_members_path(@video), params: { member_ids: [ "" ] }
    assert_equal [ @lead.id ], @video.reload.member_ids, "Teamleiter bleiben immer Mitglied"
    assert @video.memberships.find_by!(user: @lead).lead?
  end

  test "Gruppenverwaltung nur für Teamleiter der Gruppe und Chat-Organisatoren" do
    sign_in_as @other
    get chat_room_members_path(@video)
    assert_response :forbidden

    sign_out
    sign_in_as users(:subadmin)
    get chat_room_members_path(@video)
    assert_response :forbidden, "ohne Chat-Recht kein Zugriff"

    users(:subadmin).update!(permissions: %w[chat])
    get chat_room_members_path(@video)
    assert_response :success
  end

  test "offene Kanäle haben keine Mitgliederverwaltung" do
    chat_rooms(:helpers).memberships.create!(user: @lead, lead: true)
    sign_in_as @lead
    get chat_room_members_path(chat_rooms(:helpers))
    assert_response :forbidden
  end

  test "Admin ernennt Teamleiter nur unter den Mitgliedern" do
    sign_out
    sign_in_as users(:staff)
    get edit_admin_chat_room_path(@video)
    assert_select "input[name='chat_room[lead_ids][]'][value=?][checked]", @lead.id.to_s

    stranger = User.create!(email_address: "helfer4@example.com", password: "password123", role: "helper")
    patch admin_chat_room_path(@video), params: { chat_room: { member_ids: [ "", @lead.id, @other.id ], lead_ids: [ "", @other.id, stranger.id ] } }
    assert_equal [ @other.id ], @video.memberships.where(lead: true).pluck(:user_id)
  end
end
