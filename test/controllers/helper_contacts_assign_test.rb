require "test_helper"

class HelperContactsAssignTest < ActionDispatch::IntegrationTest
  setup do
    sign_in_as users(:staff)
    cookies[:locale] = "de"
    @event = events(:summer)
    area = HelperArea.create!(name: "Rennen", position: 1)
    @position = HelperPosition.create!(area: area, name: "Starter", default_day: "friday", position: 1)
    @assignment = HelperAssignment.create!(event: @event, helper_position: @position, day: "friday")
    @max = HelperContact.create!(first_name: "Max", last_name: "Muster")
    @eva = HelperContact.create!(first_name: "Eva", last_name: "Frei")
  end

  test "Liste bietet freie Positionen zur Auswahl an" do
    get helper_contacts_path(event_id: @event.id)
    assert_response :success
    assert_select "select[name=assignment_id] optgroup[label=Rennen] option", /Starter/
  end

  test "Position zuweisen und wieder entfernen" do
    patch assign_helper_contact_path(@max), params: { event_id: @event.id, assignment_id: @assignment.id }
    assert_redirected_to helper_contacts_path(event_id: @event.id)
    assert_equal @max, @assignment.reload.helper_contact

    get helper_contacts_path(event_id: @event.id)
    assert_select "span", /Starter/

    patch unassign_helper_contact_path(@max, assignment_id: @assignment.id)
    assert_nil @assignment.reload.helper_contact
  end

  test "Besetzte Position wird nicht überschrieben" do
    @assignment.update!(helper_contact: @max)
    patch assign_helper_contact_path(@eva), params: { event_id: @event.id, assignment_id: @assignment.id }
    follow_redirect!
    assert_select "#alert", /schon besetzt/
    assert_equal @max, @assignment.reload.helper_contact
  end

  test "Fahrer dürfen keine Positionen zuweisen" do
    sign_in_as users(:rider_user)
    patch assign_helper_contact_path(@max), params: { event_id: @event.id, assignment_id: @assignment.id }
    assert_response :forbidden
    assert_nil @assignment.reload.helper_contact
  end
end
