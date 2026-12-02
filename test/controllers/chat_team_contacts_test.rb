require "test_helper"

class ChatTeamContactsTest < ActionDispatch::IntegrationTest
  include ActiveJob::TestHelper

  setup do
    @lead = users(:helper)
    @room = chat_rooms(:video)
    @room.update!(contact_category: "Stream")
    ChatMembership.where(chat_room: @room, user: @lead).delete_all
    ChatMembership.create!(chat_room: @room, user: @lead, lead: true)
    @contact = HelperContact.create!(first_name: "Mia", last_name: "Kamera", email: "mia@example.com", category: "Stream")
    @foreign = HelperContact.create!(first_name: "Rudi", last_name: "Rettung", email: "rudi@example.com", category: "Rettung")
    sign_in_as @lead
    cookies[:locale] = "en"
  end

  def add(attributes) = post(chat_room_team_contacts_path(@room), params: { contact: attributes })

  test "Teamleiter sieht nur die Personen seines Bereichs" do
    get chat_room_members_path(@room)
    assert_response :success
    assert_select "p", /Mia Kamera/
    assert_select "p", { text: /Rudi Rettung/, count: 0 }
  end

  test "Person hinzufügen landet in der Kategorie" do
    assert_difference "HelperContact.count", 1 do
      add(first_name: "Neu", last_name: "Person", email: "Neu.Person@example.com", phone: "0660 1")
    end
    assert_equal "Stream", HelperContact.find_by!(email: "neu.person@example.com").category
  end

  test "bekannte Adresse aus anderem Bereich wird nicht umgehängt" do
    assert_no_difference "HelperContact.count" do
      add(first_name: "Rudi", last_name: "R", email: "rudi@example.com")
    end
    assert_equal "Rettung", @foreign.reload.category
    assert_match "another area", flash[:alert]
  end

  test "Einladen verschickt die Helfer-Einladung für diese Gruppe" do
    assert_enqueued_jobs(1, only: ActionMailer::MailDeliveryJob) { post invite_chat_room_team_contact_path(@room, @contact) }
    invitation = Invitation.order(:id).last
    assert_equal [ "mia@example.com", "helper", [ @room.id ] ], [ invitation.email, invitation.role, invitation.chat_room_ids ]

    user = invitation.accept!(password: "sehr-geheim-1", password_confirmation: "sehr-geheim-1")
    assert @room.readable_by?(user)
    assert_equal user, @contact.reload.user
  end

  test "Einladung ohne Gruppe führt über die Kategorie trotzdem in die Gruppe" do
    invitation = Invitation.create!(email: "mia@example.com", role: "helper", locale: "en", invited_by: users(:staff))
    user = invitation.accept!(password: "sehr-geheim-1", password_confirmation: "sehr-geheim-1")
    assert @room.readable_by?(user)
    assert_not @room.reload.led_by?(user)
  end

  test "vorgemerkte Teamleitung gilt ab der Annahme" do
    invitation = Invitation.create!(email: "mia@example.com", role: "helper", locale: "en", chat_room_ids: [ @room.id ],
                                    lead_chat_room_ids: [ @room.id ], invited_by: users(:staff))
    user = invitation.accept!(password: "sehr-geheim-1", password_confirmation: "sehr-geheim-1")
    assert @room.reload.led_by?(user)
  end

  test "Entfernen nimmt aus Bereich und Gruppe, behält Kontakt und Konto" do
    user = User.create!(email_address: "mia@example.com", password: "sehr-geheim-1", role: "helper")
    @contact.update!(user: user)
    @room.memberships.create!(user: user)

    assert_no_difference [ "HelperContact.count", "User.count" ] do
      delete chat_room_team_contact_path(@room, @contact)
    end
    assert_nil @contact.reload.category
    assert_not @room.reload.readable_by?(user)
  end

  test "Entfernen macht eine offene Einladung für den Bereich ungültig" do
    post invite_chat_room_team_contact_path(@room, @contact)
    invitation = Invitation.order(:id).last
    delete chat_room_team_contact_path(@room, @contact)
    assert_nil Invitation.find_pending(invitation.token)
  end

  test "Teamleiter und fremde Kontakte sind geschützt" do
    other_lead = User.create!(email_address: "mia@example.com", password: "sehr-geheim-1", role: "helper")
    @contact.update!(user: other_lead)
    @room.memberships.create!(user: other_lead, lead: true)
    delete chat_room_team_contact_path(@room, @contact)
    assert_equal "Stream", @contact.reload.category

    delete chat_room_team_contact_path(@room, @foreign)
    assert_response :not_found
    assert_equal "Rettung", @foreign.reload.category
  end

  test "ohne Leitung oder ohne verbundene Kategorie kein Zugriff" do
    ChatMembership.find_by!(chat_room: @room, user: @lead).update!(lead: false)
    add(first_name: "X", last_name: "Y")
    assert_response :forbidden

    ChatMembership.find_by!(chat_room: @room, user: @lead).update!(lead: true)
    @room.update!(contact_category: nil)
    add(first_name: "X", last_name: "Y")
    assert_response :forbidden
  end
end
