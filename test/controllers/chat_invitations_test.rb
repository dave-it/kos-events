require "test_helper"

class ChatInvitationsTest < ActionDispatch::IntegrationTest
  include ActiveJob::TestHelper

  setup do
    @lead = users(:helper)
    @room = chat_rooms(:video)
    ChatMembership.where(chat_room: @room, user: @lead).delete_all
    ChatMembership.create!(chat_room: @room, user: @lead, lead: true)
    sign_in_as @lead
    cookies[:locale] = "en"
  end

  def invite(email, room: @room)
    post chat_room_invitations_path(room), params: { email: email }
  end

  test "Teamleiter sieht das Einladungsformular auf der Mitgliederseite" do
    get chat_room_members_path(@room)
    assert_response :success
    assert_select "form[action=?] input[type=email]", chat_room_invitations_path(@room)
  end

  test "Teamleiter lädt als Helfer in genau diese Gruppe ein, auf Englisch" do
    assert_difference "Invitation.count", 1 do
      assert_enqueued_jobs(1, only: ActionMailer::MailDeliveryJob) { invite("  Neu@Example.com ") }
    end
    assert_redirected_to chat_room_members_path(@room)
    invitation = Invitation.order(:id).last
    assert_equal [ "neu@example.com", "helper", "en", [ @room.id ], @lead.id ],
                 [ invitation.email, invitation.role, invitation.locale, invitation.chat_room_ids, invitation.invited_by_id ]

    follow_redirect!
    assert_select "li", /neu@example.com/

    user = invitation.accept!(password: "sehr-geheim-1", password_confirmation: "sehr-geheim-1")
    assert user.helper_role?
    assert @room.readable_by?(user)
    assert_not @room.reload.led_by?(user)
  end

  test "zusätzliche Rolle oder Gruppe lässt sich nicht mitschicken" do
    post chat_room_invitations_path(@room), params: { email: "neu@example.com", role: "staff", chat_room_ids: [ chat_rooms(:helpers).id ] }
    invitation = Invitation.order(:id).last
    assert_equal "helper", invitation.role
    assert_equal [ @room.id ], invitation.chat_room_ids
  end

  test "Mitglied ohne Leitung darf nicht einladen" do
    ChatMembership.find_by!(chat_room: @room, user: @lead).update!(lead: false)
    assert_no_difference "Invitation.count" do
      invite("neu@example.com")
    end
    assert_response :forbidden
    get chat_room_members_path(@room)
    assert_response :forbidden
  end

  test "Leitung gilt nur für die eigene Gruppe und nur für eingeschränkte Gruppen" do
    other = ChatRoom.create!(name_de: "Sportliche Helfer Test", name_en: "Sport", audience: %w[helper], restricted: true)
    invite("neu@example.com", room: other)
    assert_includes [ 403, 404 ], response.status

    assert_no_difference "Invitation.count" do
      invite("neu@example.com", room: chat_rooms(:helpers))
    end
    assert_response :forbidden
  end

  test "ungültige Adresse, vorhandenes Konto und gesperrte Anmeldung" do
    assert_no_difference "Invitation.count" do
      invite("keine-adresse")
      assert_match "valid email", flash[:alert]

      invite(users(:staff).email_address)
      assert_match "already has an account", flash[:alert]

      Rails.configuration.x.login_open = false
      begin
        sign_out
        sign_in_as users(:staff)
        invite("neu@example.com")
        assert_match "Sign-in is closed", flash[:alert]
      ensure
        Rails.configuration.x.login_open = true
      end
    end
  end

  test "Einladung für eine andere Rolle bleibt unangetastet" do
    other = Invitation.create!(email: "gast@neu.example", role: "visitor", locale: "en", invited_by: users(:staff))
    assert_no_difference "Invitation.count" do
      assert_no_enqueued_jobs(only: ActionMailer::MailDeliveryJob) { invite("gast@neu.example") }
    end
    assert_equal [ "visitor", [] ], [ other.reload.role, other.chat_room_ids ]
    assert_match "another kind", flash[:alert]
  end

  test "offene Helfer-Einladung bekommt die Gruppe dazu und lässt sich dann nicht zurückziehen" do
    group = ChatRoom.create!(name_de: "Andere Gruppe", name_en: "Other", audience: %w[helper], restricted: true)
    existing = Invitation.create!(email: "doppelt@example.com", role: "helper", locale: "en", chat_room_ids: [ group.id ], invited_by: users(:staff))
    assert_no_difference "Invitation.count" do
      invite("doppelt@example.com")
    end
    assert_equal [ group.id, @room.id ], existing.reload.chat_room_ids

    delete chat_room_invitation_path(@room, existing)
    assert_response :forbidden
    assert existing.reload.expires_at.future?
  end

  test "eigene Einladung zurückziehen, fremde nicht" do
    invite("tippfehler@example.com")
    own = Invitation.order(:id).last
    delete chat_room_invitation_path(@room, own)
    assert_redirected_to chat_room_members_path(@room)
    assert_nil Invitation.find_pending(own.token)

    foreign = Invitation.create!(email: "orga@example.com", role: "helper", locale: "en", chat_room_ids: [ @room.id ], invited_by: users(:staff))
    delete chat_room_invitation_path(@room, foreign)
    assert_response :forbidden
    assert foreign.reload.expires_at.future?
  end

  test "Admin darf ebenfalls einladen" do
    sign_out
    sign_in_as users(:staff)
    assert_difference "Invitation.count", 1 do
      invite("neu@example.com")
    end
  end
end
