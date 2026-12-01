require "test_helper"

class Admin::ChatGroupsTest < ActionDispatch::IntegrationTest
  setup do
    sign_in_as users(:staff)
    cookies[:locale] = "de"
    @room = chat_rooms(:video)
    @helper = users(:helper)
  end

  test "Mitglieder eines Gruppenkanals festlegen, nur aus der Zielgruppe" do
    get edit_admin_chat_room_path(@room)
    assert_response :success
    assert_select "input[name='chat_room[restricted]']"
    assert_select "input[type=checkbox][value=?]", @helper.id.to_s
    assert_select "input[type=checkbox][value=?]", users(:rider_user).id.to_s, count: 0

    patch admin_chat_room_path(@room), params: { chat_room: { member_ids: [ "", @helper.id, users(:rider_user).id ] } }
    assert_equal [ @helper.id ], @room.reload.member_ids

    patch admin_chat_room_path(@room), params: { chat_room: { member_ids: [ "" ] } }
    assert_empty @room.reload.member_ids
  end

  test "Kanal als Gruppe markieren" do
    patch admin_chat_room_path(chat_rooms(:helpers)), params: { chat_room: { restricted: "1" } }
    assert chat_rooms(:helpers).reload.restricted?
    get admin_chat_rooms_path
    assert_select "span", /Gruppe · 0 Mitglieder/
  end

  test "Einladung mit Gruppen: Helfer tritt nach der Registrierung bei" do
    get new_admin_user_path
    assert_select "input[name='invitation[chat_room_ids][]'][value=?]", @room.id.to_s

    assert_difference "Invitation.count", 1 do
      post admin_users_path, params: { invitation: { email: "neu@example.com", role: "helper", locale: "en", chat_room_ids: [ "", @room.id, chat_rooms(:helpers).id ] } }
    end
    invitation = Invitation.find_by!(email: "neu@example.com")
    user = invitation.accept!(password: "password123", password_confirmation: "password123")

    assert_equal [ @room ], user.chat_memberships.map(&:chat_room), "Nur eingeschränkte Kanäle werden zugeordnet"
    assert @room.readable_by?(user)
  end

  test "Gruppe passt nur zur Rolle der Zielgruppe" do
    invitation = Invitation.create!(email: "fahrer@example.com", role: "visitor", invited_by: users(:staff), chat_room_ids: [ @room.id ])
    user = invitation.accept!(password: "password123", password_confirmation: "password123")
    assert_empty user.chat_memberships
  end

  test "Konto löschen entfernt die Mitgliedschaften" do
    @room.memberships.create!(user: @helper)
    assert_difference "ChatMembership.count", -1 do
      delete admin_user_path(@helper)
    end
  end
end
