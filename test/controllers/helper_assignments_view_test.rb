require "test_helper"

class HelperAssignmentsViewTest < ActionDispatch::IntegrationTest
  setup do
    cookies[:locale] = "de"
    @helper = users(:helper)
    @contact = HelperContact.create!(first_name: "Hanna", last_name: "Helfer", email: @helper.email_address, user: @helper)
    area = HelperArea.create!(name: "Rennen")
    @position = HelperPosition.create!(area: area, section: "Haus", name: "K-OS Operator", description: "Trägt die Heatresultate ein.",
                                       starter_pack: "Steigeisen\nFunkgerät", equipment: "Laptop")
    @event = events(:summer)
  end

  test "Helfer sehen ihre Einsätze mit Zeit, Treffpunkt, Starterpaket und Ausrüstung" do
    @event.helper_assignments.create!(helper_position: @position, helper_contact: @contact, day: "saturday",
                                      meeting_at: @event.starts_at.change(hour: 15, min: 0), meeting_point: "Zeitnehmerhaus", notes: "Ersatzakku mitnehmen")
    sign_in_as @helper
    get guest_path
    assert_response :success
    assert_select "h2", "Deine Einsätze"
    assert_select "li", /Haus · K-OS Operator/
    assert_select "li", /15:00/
    assert_select "li", /Zeitnehmerhaus/
    assert_select "li", /Steigeisen and Funkgerät|Steigeisen und Funkgerät/
    assert_select "li", /Laptop/
    assert_select "li", /Ersatzakku mitnehmen/
  end

  test "ohne Einsätze, ohne Verknüpfung oder bei vergangenen Events gibt es den Abschnitt nicht" do
    sign_in_as @helper
    get guest_path
    assert_select "h2", text: "Deine Einsätze", count: 0

    past = Event.create!(name: "Letztes Jahr", starts_at: 1.year.ago)
    past.helper_assignments.create!(helper_position: @position, helper_contact: @contact)
    get guest_path
    assert_select "h2", text: "Deine Einsätze", count: 0

    @contact.update!(user: nil)
    @event.helper_assignments.create!(helper_position: @position, helper_contact: @contact)
    get guest_path
    assert_select "h2", text: "Deine Einsätze", count: 0
  end

  test "andere sehen fremde Einsätze nicht" do
    @event.helper_assignments.create!(helper_position: @position, helper_contact: @contact)
    other = User.create!(email_address: "helfer7@example.com", password: "password123", role: "helper")
    sign_in_as other
    get guest_path
    assert_select "h2", text: "Deine Einsätze", count: 0
  end
end
