require "test_helper"

class Admin::SettingsControllerTest < ActionDispatch::IntegrationTest
  setup do
    sign_in_as users(:staff)
    cookies[:locale] = "en"
  end

  test "Nur das Team sieht die Einstellungen" do
    sign_out
    sign_in_as users(:rider_user)
    get admin_settings_path
    assert_response :forbidden
    patch admin_settings_path, params: { user: { atsx_username: "x", atsx_password: "y" } }
    assert_response :forbidden
    assert_nil users(:rider_user).reload.atsx_username
  end

  test "Seite zeigt das Formular, solange nichts hinterlegt ist" do
    get admin_settings_path
    assert_response :success
    assert_select "h2", "ATSX access"
    assert_select "input[name='user[atsx_username]']"
    assert_select "input[type=password][name='user[atsx_password]']"
    assert_select "span", "Not set up"
    assert_select "button", text: "Remove ATSX access", count: 0
  end

  test "Benutzername und Passwort speichern, Passwort liegt verschlüsselt und wird nie ausgegeben" do
    patch admin_settings_path, params: { user: { atsx_username: "  race.admin ", atsx_password: "geheim-pw-123" } }
    assert_redirected_to admin_settings_path

    user = users(:staff).reload
    assert_equal "race.admin", user.atsx_username
    assert_equal "geheim-pw-123", user.atsx_password
    assert user.atsx_configured?

    raw = User.connection.select_value("SELECT atsx_password FROM users WHERE id = #{user.id}")
    assert_not_includes raw.to_s, "geheim-pw-123", "Das Passwort darf nicht im Klartext gespeichert sein"

    follow_redirect!
    assert_select "span", "Saved"
    assert_select "input[name='user[atsx_password]'][value]", count: 0
    assert_not_includes response.body, "geheim-pw-123"
    assert_select "input[name='user[atsx_username]'][value=?]", "race.admin"
  end

  test "Leeres Passwortfeld lässt das gespeicherte Passwort unverändert" do
    users(:staff).update!(atsx_username: "alt", atsx_password: "altes-pw")
    patch admin_settings_path, params: { user: { atsx_username: "neu", atsx_password: "" } }
    user = users(:staff).reload
    assert_equal [ "neu", "altes-pw" ], [ user.atsx_username, user.atsx_password ]
  end

  test "Zugang entfernen" do
    users(:staff).update!(atsx_username: "alt", atsx_password: "altes-pw")
    get admin_settings_path
    assert_select "button", "Remove ATSX access"

    patch admin_settings_path, params: { remove_atsx: 1 }
    assert_redirected_to admin_settings_path
    user = users(:staff).reload
    assert_nil user.atsx_username
    assert_nil user.atsx_password
    assert_not user.atsx_configured?
  end

  test "Das Passwort steht nicht im Protokoll" do
    filtered = ActiveSupport::ParameterFilter.new(Rails.application.config.filter_parameters)
                                             .filter("user" => { "atsx_username" => "race.admin", "atsx_password" => "geheim" })
    assert_equal "[FILTERED]", filtered["user"]["atsx_password"]
  end
end
