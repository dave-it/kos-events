require "test_helper"

class Admin::ContactsTest < ActionDispatch::IntegrationTest
  setup do
    Rider.find_each { |rider| Contact.attach!(rider) } # Fixtures laufen ohne Callbacks
    @anna = riders(:anna)
    cookies[:locale] = "en"
  end

  def staff = sign_in_as(users(:staff))

  test "Fahrer und Helfer mit gleicher E-Mail teilen sich einen Kontakt" do
    helper = HelperContact.create!(first_name: "Annie", last_name: "Fast", email: "ANNA@example.com", phone: "0660 1", category: "Stream")
    contact = helper.reload.contact
    assert_equal @anna.reload.contact, contact
    assert_equal [ "Anna Fast", "anna@example.com", "0660 1" ], [ contact.name, contact.email, contact.phone ], "Name vom Fahrerprofil"
    assert_equal users(:rider_user), contact.account
  end

  test "neue Profile bekommen ihren Kontakt, Löschen räumt verwaiste auf" do
    helper = HelperContact.create!(first_name: "Mia", last_name: "Neu")
    contact = helper.reload.contact
    assert_equal "Mia Neu", contact.name
    helper.destroy!
    assert_not Contact.exists?(contact.id)
  end

  test "Übersicht mit Filtern und Suche" do
    HelperContact.create!(first_name: "Anna", last_name: "Fast", email: "anna@example.com", category: "Stream")
    Contact.create!(title: "Gemeinde Obdach", email: "amt@example.com")
    staff
    get admin_contacts_path
    assert_response :success
    assert_select "td", /Gemeinde Obdach/
    get admin_contacts_path(kind: "both")
    assert_select "tbody tr", 1
    get admin_contacts_path(q: "obdach")
    assert_select "tbody tr", 1
  end

  test "Dubletten prüfen, zusammenführen oder als verschieden markieren" do
    helper = HelperContact.create!(first_name: "Ben", last_name: "Slow", email: "anders@example.com", category: "Helfer")
    other = HelperContact.create!(first_name: "Fast", last_name: "Anna")
    staff
    get duplicates_admin_contacts_path
    assert_select "li", 2

    ben_contact = riders(:ben).reload.contact
    assert_difference "Contact.count", -1 do
      post merge_admin_contacts_path(keep_id: helper.reload.contact_id, other_id: ben_contact.id)
    end
    assert_equal riders(:ben).reload.contact_id, helper.reload.contact_id
    assert_equal ben_contact.id, helper.contact_id, "Der Kontakt des Fahrerprofils bleibt"

    post distinct_admin_contacts_path(keep_id: @anna.reload.contact_id, other_id: other.reload.contact_id)
    get duplicates_admin_contacts_path
    assert_select "li", 0
  end

  test "zwei Fahrerprofile lassen sich nicht zusammenführen" do
    twin = Rider.create!(firstname: "Anna", lastname: "Fast", email: "anna2@example.com")
    staff
    assert_no_difference "Contact.count" do
      post merge_admin_contacts_path(keep_id: @anna.reload.contact_id, other_id: twin.reload.contact_id)
    end
    assert_match "cannot be merged", flash[:alert]
  end

  test "Kontakt nur für die Verwaltung anlegen und löschen, Profile bleiben geschützt" do
    staff
    assert_difference "Contact.count", 1 do
      post admin_contacts_path, params: { contact: { title: "Pistenbetreiber", email: "p@example.com" } }
    end
    contact = Contact.find_by!(email: "p@example.com")
    assert_difference("Contact.count", -1) { delete admin_contact_path(contact) }
    assert_no_difference "Contact.count" do
      delete admin_contact_path(@anna.reload.contact)
    end
  end

  test "Subadmins sehen nur den Teil ihrer Rechte" do
    HelperContact.create!(first_name: "Mia", last_name: "Helferin")
    sub = users(:subadmin)
    sign_in_as sub
    get admin_contacts_path
    assert_response :forbidden

    sub.update!(permissions: %w[helpers])
    get admin_contacts_path
    assert_select "td", /Mia Helferin/
    assert_select "td", { text: /Ben Slow/, count: 0 }
    get duplicates_admin_contacts_path
    assert_response :forbidden

    sub.update!(permissions: %w[riders])
    get admin_contacts_path
    assert_select "td", /Ben Slow/
    assert_select "td", { text: /Mia Helferin/, count: 0 }
  end

  test "Teamleiter sehen in der Helferliste nur ihren Bereich" do
    room = chat_rooms(:video)
    room.update!(contact_category: "Stream")
    lead = users(:helper)
    ChatMembership.where(chat_room: room, user: lead).delete_all
    ChatMembership.create!(chat_room: room, user: lead, lead: true)
    HelperContact.create!(first_name: "Sven", last_name: "Stream", category: "Stream")
    HelperContact.create!(first_name: "Rudi", last_name: "Rettung", category: "Rettung", phone: "0664 999")

    sign_in_as lead
    get helper_contacts_path
    assert_response :success
    assert_select "body", /Sven Stream/
    assert_select "body", { text: /Rudi Rettung|0664 999/, count: 0 }
    get admin_contacts_path
    assert_response :forbidden

    outsider = User.create!(email_address: "fremd@example.com", password: "sehr-geheim-1", role: "helper")
    get chat_room_members_path(room)
    assert_select "span", { text: outsider.email_address, count: 0 }
  end
end
