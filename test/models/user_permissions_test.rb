require "test_helper"

class UserPermissionsTest < ActiveSupport::TestCase
  test "Admin darf alles, Subadmin nur die gewählten Rechte, alle anderen nichts" do
    User::PERMISSIONS.each { |permission| assert users(:staff).can?(permission) }
    assert users(:subadmin).can?(:lineup)
    assert users(:subadmin).can?("waivers")
    assert_not users(:subadmin).can?(:events)
    assert_not users(:subadmin).can?(:chat)
    assert_not users(:rider_user).can?(:lineup)
    assert_not users(:helper).can?(:waivers)
  end

  test "Team sind Admin und Subadmin" do
    assert users(:staff).team?
    assert users(:subadmin).team?
    assert_not users(:rider_user).team?
    assert_not users(:helper).team?
  end

  test "Team kommt auch bei gesperrter Anmeldung hinein" do
    Rails.configuration.x.login_open = false
    assert users(:staff).login_allowed?
    assert users(:subadmin).login_allowed?
    assert_not users(:helper).login_allowed?
    assert_not users(:rider_user).login_allowed?
  ensure
    Rails.configuration.x.login_open = true
  end

  test "unbekannte Rechte sind ungültig, leere Einträge fallen weg" do
    user = users(:subadmin)
    user.permissions = [ "", "lineup", "lineup", "alles" ]
    assert_not user.valid?
    user.permissions = [ "", "lineup", "lineup" ]
    assert user.valid?
    assert_equal [ "lineup" ], user.permissions
  end

  test "Chat-Organisator ist Admin oder Subadmin mit Chat-Recht" do
    assert users(:staff).chat_organizer?
    assert_not users(:subadmin).chat_organizer?
    users(:subadmin).update!(permissions: %w[chat])
    assert users(:subadmin).chat_organizer?
    assert users(:subadmin).app_user?
  end
end
