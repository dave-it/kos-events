require "test_helper"

class Admin::HelperPlanTest < ActionDispatch::IntegrationTest
  TURBO = { "Accept" => "text/vnd.turbo-stream.html" }.freeze

  setup do
    sign_in_as users(:staff)
    cookies[:locale] = "en"
    @event = events(:summer)
    area = HelperArea.create!(name: "Sicherheit", position: 2)
    @rescue = HelperPosition.create!(area: area, name: "Bergrettung", description: "Birgt Fahrer", starter_pack: "Wärmer\nFunkgerät",
                                     equipment: "Schaufel", default_day: "friday", default_meeting_time: "16:30", position: 1)
    @goal = HelperPosition.create!(area: area, section: "Ziel", name: "Streckenposten", default_day: "saturday", default_meeting_time: "09:15", position: 2)
    @inactive = HelperPosition.create!(area: area, name: "Alt", active: false, position: 3)
    @max = HelperContact.create!(first_name: "Max", last_name: "Muster", category: "Helfer", email: "max@example.com")
  end

  test "Plan anlegen aus den aktiven Vorlagen, nur einmal" do
    get admin_event_helper_plan_path(@event)
    assert_response :success
    assert_select "p", /No positions in this plan yet/

    assert_difference "@event.helper_assignments.count", 2 do
      post generate_admin_event_helper_plan_path(@event)
    end
    assert_redirected_to admin_event_helper_plan_path(@event)
    follow_redirect!
    assert_select "#notice", /2 positions added/

    assert_no_difference "@event.helper_assignments.count" do
      post generate_admin_event_helper_plan_path(@event)
    end
    assert_equal [ "friday", "saturday" ], @event.helper_assignments.order(:day).pluck(:day).sort
    friday = @event.helper_assignments.find_by!(helper_position: @rescue)
    assert_equal [ 0, 0 ], [ (friday.meeting_at.to_date - @event.starts_at.to_date).to_i, friday.meeting_at.strftime("%H:%M") == "16:30" ? 0 : 1 ]
    saturday = @event.helper_assignments.find_by!(helper_position: @goal)
    assert_equal 1, (saturday.meeting_at.to_date - @event.starts_at.to_date).to_i
  end

  test "Plan zeigt Bereiche, Positionen, Starterpaket und Zähler" do
    HelperAssignment.generate_for(@event)
    @event.helper_assignments.find_by!(helper_position: @rescue).update!(helper_contact: @max)
    get admin_event_helper_plan_path(@event)
    assert_select "h2", "Sicherheit"
    assert_select "summary", "Bergrettung"
    assert_select "summary", "Ziel · Streckenposten"
    assert_select "details p", /Wärmer and Funkgerät/
    assert_select "select[name='helper_assignment[helper_contact_id]'] option[selected]", /Max Muster/
    assert_select "#helper_plan_stats", /2\s+positions\s+1\s+filled\s+1\s+open/m
    assert_select "button", "Create positions from templates"
    assert_select "a[href=?]", admin_helper_positions_path
  end

  test "Person, Tag, Zeit, Treffpunkt und Notiz zuweisen (Turbo Stream)" do
    HelperAssignment.generate_for(@event)
    assignment = @event.helper_assignments.find_by!(helper_position: @goal)

    patch admin_event_helper_assignment_path(@event, assignment), headers: TURBO,
          params: { helper_assignment: { helper_contact_id: @max.id, day: "both", meeting_at: "2027-01-29T08:45", meeting_point: "Zielhaus", notes: "Warnweste" } }
    assert_response :success
    assert_match "turbo-stream", response.body
    assert_match "helper_plan_stats", response.body

    assignment.reload
    assert_equal [ @max, "both", "Zielhaus", "Warnweste" ], [ assignment.helper_contact, assignment.day, assignment.meeting_point, assignment.notes ]
    assert_equal "08:45", assignment.meeting_at.strftime("%H:%M")

    patch admin_event_helper_assignment_path(@event, assignment), headers: TURBO, params: { helper_assignment: { helper_contact_id: "", day: "" } }
    assignment.reload
    assert_nil assignment.helper_contact
    assert_nil assignment.day
  end

  test "ungültiger Tag wird abgelehnt und gemeldet" do
    HelperAssignment.generate_for(@event)
    assignment = @event.helper_assignments.first
    patch admin_event_helper_assignment_path(@event, assignment), headers: TURBO, params: { helper_assignment: { day: "montag" } }
    assert_response :success
    assert_match "role=\"alert\"", response.body
    assert_not_equal "montag", assignment.reload.day
  end

  test "Position hinzufügen und entfernen" do
    get admin_event_helper_plan_path(@event)
    assert_select "details summary", "Add a position"
    assert_select "select[name='helper_assignment[helper_position_id]'] option", text: /Alt/, count: 0

    assert_difference "@event.helper_assignments.count", 1 do
      post admin_event_helper_assignments_path(@event), params: { helper_assignment: { helper_position_id: @rescue.id } }
    end
    assignment = @event.helper_assignments.last
    assert_equal "friday", assignment.day

    assert_difference "@event.helper_assignments.count", -1 do
      delete admin_event_helper_assignment_path(@event, assignment)
    end
    post admin_event_helper_assignments_path(@event), params: { helper_assignment: { helper_position_id: @inactive.id } }
    assert_response :not_found
  end

  test "Zugriff nur mit dem Helfer-Recht" do
    sign_out
    sign_in_as users(:subadmin)
    get admin_event_helper_plan_path(@event)
    assert_response :forbidden
    post generate_admin_event_helper_plan_path(@event)
    assert_response :forbidden
    get admin_helper_positions_path
    assert_response :forbidden

    users(:subadmin).update!(permissions: %w[helpers])
    get admin_event_helper_plan_path(@event)
    assert_response :success

    sign_out
    sign_in_as users(:helper)
    get admin_event_helper_plan_path(@event)
    assert_response :forbidden
  end

  test "Positions-Vorlagen anlegen, ändern, deaktivieren statt löschen" do
    get admin_helper_positions_path
    assert_response :success
    assert_select "h2", /Sicherheit/
    assert_select "a", "Streckenposten".then { |_| "Ziel · Streckenposten" }

    assert_difference "HelperPosition.count", 1 do
      post admin_helper_positions_path, params: { new_area: "Presse", helper_position: { name: "Interviews", default_day: "saturday", default_meeting_time: "10:00", starter_pack: "Mikrofon", active: "1" } }
    end
    position = HelperPosition.find_by!(name: "Interviews")
    assert_equal [ "Presse", "10:00" ], [ position.area.name, position.default_meeting_time ]

    patch admin_helper_position_path(position), params: { helper_position: { description: "Fragen an die Sieger", default_day: "" } }
    assert_equal [ "Fragen an die Sieger", nil ], [ position.reload.description, position.default_day ]

    assert_no_difference "HelperPosition.count" do
      post admin_helper_positions_path, params: { helper_position: { helper_area_id: @rescue.helper_area_id, name: "" } }
    end
    assert_response :unprocessable_entity

    @event.helper_assignments.create!(helper_position: position)
    assert_no_difference "HelperPosition.count" do
      delete admin_helper_position_path(position)
    end
    assert_not position.reload.active?

    assert_difference "HelperPosition.count", -1 do
      delete admin_helper_position_path(@inactive)
    end
  end

  test "Event-Seite verlinkt den Helferplan" do
    get admin_event_path(@event)
    assert_select "a[href=?]", admin_event_helper_plan_path(@event), text: /Helper plan/
  end

  test "Löschen-Knopf in der Kontaktliste" do
    get helper_contacts_path
    assert_select "form[action=?] button[title=?]", helper_contact_path(@max), "Delete contact"
    assert_difference "HelperContact.count", -1 do
      delete helper_contact_path(@max)
    end
  end

  test "Löschen eines Kontakts nimmt Rückmeldung und Einsatz mit, die Position bleibt" do
    HelperAssignment.generate_for(@event)
    assignment = @event.helper_assignments.find_by!(helper_position: @rescue)
    assignment.update!(helper_contact: @max)
    HelperParticipation.create!(event: @event, helper_contact: @max)

    assert_difference "HelperParticipation.count", -1 do
      delete helper_contact_path(@max)
    end
    assert_nil assignment.reload.helper_contact
    assert HelperAssignment.exists?(assignment.id)
  end
end
