require "test_helper"

class Admin::UserRightsTest < ActionDispatch::IntegrationTest
  setup do
    sign_in_as users(:staff)
    cookies[:locale] = "en"
    @sub = users(:subadmin)
  end

  test "Zugangsliste zeigt Rolle und Rechte" do
    get admin_users_path
    assert_response :success
    row = css_select("tbody tr").find { |tr| tr.text.include?("sub@example.com") }
    assert_match "Subadmin", row.text
    assert_match "Lineup & check-in", row.text
    assert_match "Check waivers", row.text
    assert_select "a[href=?]", edit_admin_user_path(@sub), text: "Edit rights"
  end

  test "Rechte eines Subadmins ändern" do
    get edit_admin_user_path(@sub)
    assert_response :success
    assert_select "input[type=checkbox][name='user[permissions][]']", User::PERMISSIONS.size
    assert_select "input[type=checkbox][value=lineup][checked]"

    patch admin_user_path(@sub), params: { user: { role: "subadmin", permissions: [ "", "events", "pages" ] } }
    assert_redirected_to admin_users_path
    assert_equal %w[events pages], @sub.reload.permissions.sort
  end

  test "ungültige Rechte werden nicht gespeichert" do
    patch admin_user_path(@sub), params: { user: { role: "subadmin", permissions: [ "gibtsnicht" ] } }
    assert_response :unprocessable_entity
    assert_equal %w[lineup waivers], @sub.reload.permissions
  end

  test "zum Admin machen löscht die Einzelrechte, zurück zum Subadmin mit Auswahl" do
    patch admin_user_path(@sub), params: { user: { role: "staff" } }
    assert @sub.reload.staff_role?
    assert_empty @sub.permissions

    patch admin_user_path(@sub), params: { user: { role: "subadmin", permissions: [ "chat" ] } }
    assert @sub.reload.subadmin_role?
    assert_equal [ "chat" ], @sub.permissions
  end

  test "die eigene Rolle lässt sich nicht ändern" do
    patch admin_user_path(users(:staff)), params: { user: { role: "subadmin", permissions: [ "lineup" ] } }
    assert_redirected_to edit_admin_user_path(users(:staff))
    assert users(:staff).reload.staff_role?
  end

  test "nur Team-Konten haben Rechte" do
    get edit_admin_user_path(users(:helper))
    assert_response :not_found
  end

  test "Subadmin einladen mit Rechten, auch bei gesperrter Anmeldung" do
    Rails.configuration.x.login_open = false
    get new_admin_user_path
    assert_select "input[type=checkbox][name='invitation[permissions][]']", User::PERMISSIONS.size

    assert_difference "Invitation.count", 1 do
      post admin_users_path, params: { invitation: { email: "marco@example.com", role: "subadmin", locale: "de", permissions: [ "", "lineup", "pages", "gibtsnicht" ] } }
    end
    invitation = Invitation.find_by!(email: "marco@example.com")
    assert_equal %w[lineup pages], invitation.permissions

    sign_out
    get invitation_path(invitation.token)
    assert_response :success, "Team-Einladungen gelten auch bei gesperrter Anmeldung"
    patch invitation_path(invitation.token), params: { password: "password123", password_confirmation: "password123" }
    user = User.find_by!(email_address: "marco@example.com")
    assert user.subadmin_role?
    assert_equal %w[lineup pages], user.permissions
    assert user.login_allowed?
  ensure
    Rails.configuration.x.login_open = true
  end

  test "Rechte bei der Einladung gelten nur für Subadmins" do
    post admin_users_path, params: { invitation: { email: "helfer3@example.com", role: "helper", locale: "en", permissions: [ "events" ] } }
    assert_empty Invitation.find_by!(email: "helfer3@example.com").permissions
  end

  test "Einladungs-Mail für Subadmins" do
    invitation = Invitation.create!(email: "julia@example.com", role: "subadmin", invited_by: users(:staff), permissions: %w[lineup], locale: "en")
    mail = InvitationMailer.invite(invitation)
    assert_equal "Invitation to the Ice Cross Austria Hub team", mail.subject
    assert_match "subadmin", mail.text_part.body.to_s
  end
end
