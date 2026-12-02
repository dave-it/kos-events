require "test_helper"

class Admin::HelpersPermissionTest < ActionDispatch::IntegrationTest
  setup do
    cookies[:locale] = "en"
    @sub = users(:subadmin)
    @sub.update!(permissions: %w[lineup helpers])
    sign_in_as @sub
  end

  test "Subadmin mit Helfer-Recht sieht die User-Liste, aber nur Helfer und Besucher" do
    get admin_users_path
    assert_response :success
    assert_equal [ "Events", "Contacts", "User", "Volunteers", "Settings" ], css_select("header nav a").map(&:text)
    listed = css_select("#users tbody tr td:nth-child(2)").map { |td| td.text.strip }
    assert_includes listed, "helfer@example.com"
    assert_not_includes listed, "staff@example.com"
    assert_not_includes listed, "sub@example.com"
  end

  test "Einladen: nur Helfer und Besucher, keine Rechte vergeben" do
    get new_admin_user_path
    assert_response :success
    assert_equal %w[helper visitor], css_select("select[name='invitation[role]'] option").map { |o| o["value"] }
    assert_select "input[type=checkbox][name='invitation[permissions][]']", 0

    assert_difference "Invitation.count", 1 do
      post admin_users_path, params: { invitation: { email: "neuer-helfer@example.com", role: "helper", locale: "en", chat_room_ids: [ "", chat_rooms(:video).id ], permissions: %w[events] } }
    end
    invitation = Invitation.find_by!(email: "neuer-helfer@example.com")
    assert_empty invitation.permissions
    assert_equal [ chat_rooms(:video).id ], invitation.chat_room_ids
  end

  test "Team-Rollen kann ein Subadmin nicht einladen" do
    %w[staff subadmin].each do |role|
      assert_no_difference "Invitation.count" do
        post admin_users_path, params: { invitation: { email: "#{role}@example.com", role: role, locale: "en", permissions: User::PERMISSIONS } }
      end
      assert_response :unprocessable_entity
    end
  end

  test "Helfer-Zugang entziehen, Team-Konten nicht" do
    assert_difference "User.count", -1 do
      delete admin_user_path(users(:helper))
    end
    delete admin_user_path(users(:staff))
    assert_response :not_found
    assert User.exists?(users(:staff).id)
  end

  test "Rollen und Rechte ändert nur ein Admin" do
    get edit_admin_user_path(users(:subadmin))
    assert_response :forbidden
    patch admin_user_path(users(:subadmin)), params: { user: { role: "staff" } }
    assert_response :forbidden
    assert users(:subadmin).reload.subadmin_role?
  end

  test "ohne Helfer-Recht kein Zugang" do
    @sub.update!(permissions: %w[lineup])
    get admin_users_path
    assert_response :forbidden
    post admin_users_path, params: { invitation: { email: "x@example.com", role: "helper", locale: "en" } }
    assert_response :forbidden
  end

  test "Startseite nur mit Helfer-Recht führt zu den Zugängen" do
    @sub.update!(permissions: %w[helpers])
    get start_path
    assert_redirected_to admin_users_path
  end

  test "Admin sieht weiterhin alle Zugänge und die Rechte-Auswahl" do
    sign_out
    sign_in_as users(:staff)
    get new_admin_user_path
    assert_equal %w[staff subadmin helper visitor], css_select("select[name='invitation[role]'] option").map { |o| o["value"] }
    assert_select "input[type=checkbox][name='invitation[permissions][]']", User::PERMISSIONS.size
    assert_includes User::PERMISSIONS, "helpers"
  end
end
