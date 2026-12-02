require "test_helper"

class Admin::SubadminTest < ActionDispatch::IntegrationTest
  setup do
    @sub = users(:subadmin) # Rechte: lineup, waivers
    @event = events(:summer)
    cookies[:locale] = "en"
  end

  def sign_in_sub(*permissions)
    @sub.update!(permissions: permissions) if permissions.any?
    sign_in_as @sub
  end

  test "Subadmin mit Aufstellung und Waivern sieht nur diese Bereiche" do
    sign_in_sub
    get admin_events_path
    assert_response :success
    get admin_event_path(@event)
    assert_response :success
    assert_select "a[href=?]", edit_admin_event_path(@event), count: 0
    assert_select "button", text: "Delete", count: 0
    assert_select "a[href=?]", admin_event_waivers_path(@event)
    assert_select "summary", text: /Manage categories/, count: 0
    get admin_event_waivers_path(@event)
    assert_response :success

    get new_admin_event_path
    assert_response :forbidden
    get edit_admin_event_path(@event)
    assert_response :forbidden
    delete admin_event_path(@event)
    assert_response :forbidden
    assert Event.exists?(@event.id)
    get admin_riders_path
    assert_response :forbidden
    get admin_pages_path
    assert_response :forbidden
    get admin_chat_rooms_path
    assert_response :forbidden
    get admin_users_path
    assert_response :forbidden
    get edit_admin_user_path(@sub)
    assert_response :forbidden
  end

  test "Navigation zeigt nur erlaubte Bereiche" do
    sign_in_sub
    get admin_events_path
    nav = css_select("header nav a").map(&:text)
    assert_equal [ "Events", "Settings" ], nav

    sign_out
    sign_in_as users(:staff)
    get admin_events_path
    assert_equal [ "Events", "Training", "Contacts", "Riders", "User", "Pages", "Chat", "Volunteers", "Mails", "Settings" ], css_select("header nav a").map(&:text)
  end

  test "Check-in, Umschalten und Abgleich gehören zur Aufstellung" do
    sign_in_sub
    registration = registrations(:anna_summer)
    patch toggle_admin_event_registration_path(@event, registration, field: "fee")
    assert registration.reload.fee_paid?
    post check_in_all_admin_event_registrations_path(@event)
    assert registration.reload.checked_in?
    post admin_event_atsx_sync_path(@event)
    assert_redirected_to edit_admin_event_path(@event).then { admin_settings_path }, "ohne ATSX-Zugang geht es zu den Einstellungen"
    assert_response :redirect
  end

  test "ohne Aufstellungsrecht gibt es keine Check-ins" do
    sign_in_sub "waivers"
    registration = registrations(:anna_summer)
    patch toggle_admin_event_registration_path(@event, registration, field: "fee")
    assert_response :forbidden
    assert_not registration.reload.fee_paid?
    get admin_event_path(@event)
    assert_response :forbidden
    get admin_events_path
    assert_response :forbidden
  end

  test "Subadmin mit Event-Recht bearbeitet Events und Kategorien, sieht aber keine Aufstellung" do
    sign_in_sub "events"
    get admin_events_path
    assert_select "a[href=?]", edit_admin_event_path(@event)
    get edit_admin_event_path(@event)
    assert_response :success
    patch admin_event_path(@event), params: { event: { name: "Umbenannt" } }
    assert_equal "Umbenannt", @event.reload.name
    post admin_event_categories_path(@event), params: { category: { name: "Neu" } }
    assert @event.categories.exists?(name: "Neu")
    get admin_event_path(@event)
    assert_response :forbidden
  end

  test "Fahrer-, Seiten- und Chat-Rechte" do
    sign_in_sub "riders"
    get admin_riders_path
    assert_response :success
    get admin_pages_path
    assert_response :forbidden

    sign_in_sub "pages"
    get admin_pages_path
    assert_response :success
    get admin_riders_path
    assert_response :forbidden

    sign_in_sub "chat"
    get admin_chat_rooms_path
    assert_response :success
  end

  test "Startseite führt zum ersten erlaubten Bereich" do
    sign_in_sub "pages"
    get start_path
    assert_redirected_to admin_pages_path

    sign_in_sub "chat", "riders"
    get start_path
    assert_redirected_to admin_riders_path

    @sub.update!(permissions: [])
    get start_path
    assert_redirected_to admin_settings_path
    get admin_settings_path
    assert_response :success

    sign_out
    sign_in_as users(:staff)
    get start_path
    assert_redirected_to admin_events_path
  end

  test "Einstellungen (ATSX-Zugang) hat jeder im Team" do
    sign_in_sub
    patch admin_settings_path, params: { user: { atsx_username: "sub.admin", atsx_password: "geheim-pw" } }
    assert_equal "sub.admin", @sub.reload.atsx_username
    assert_equal "geheim-pw", @sub.atsx_password
  end

  test "Chat: Subadmin mit Chat-Recht ist Organisator, ohne Recht gibt es keinen Chat" do
    sign_in_sub
    get chat_rooms_path
    assert_response :forbidden

    @sub.update!(permissions: %w[chat])
    get chat_rooms_path
    assert_response :success
    assert_select "a", /Volunteer announcements/
    assert_difference "ChatMessage.count", 1 do
      post chat_room_messages_path(chat_rooms(:announcements)), params: { chat_message: { body: "Briefing um 8" } }, as: :turbo_stream
    end
  end

  test "Rechte werden von Fahrern und Helfern nie erreicht" do
    sign_in_as users(:rider_user)
    get admin_events_path
    assert_response :forbidden
    sign_out
    sign_in_as users(:helper)
    get admin_events_path
    assert_response :forbidden
  end
end
