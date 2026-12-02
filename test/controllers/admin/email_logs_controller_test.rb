require "test_helper"

class Admin::EmailLogsControllerTest < ActionDispatch::IntegrationTest
  setup do
    cookies[:locale] = "en"
    EmailLog.create!(recipient: "anna@example.com", subject: "Welcome", kind: "invitation#welcome")
    EmailLog.create!(recipient: "ben@example.com", subject: "Reset", kind: "passwords#reset", status: "failed", error: "IOError: weg")
  end

  test "Admin sieht das Protokoll, kann suchen und Fehler filtern" do
    sign_in_as users(:staff)
    get admin_email_logs_path
    assert_response :success
    assert_select "tbody tr", 2
    assert_select "header nav a", "Mails"
    get admin_email_logs_path(q: "anna")
    assert_select "tbody tr", 1
    get admin_email_logs_path(status: "failed")
    assert_select "tbody tr", 1
    assert_select "td", /IOError: weg/
  end

  test "Subadmins und andere haben keinen Zugriff" do
    users(:subadmin).update!(permissions: User::PERMISSIONS)
    sign_in_as users(:subadmin)
    get admin_email_logs_path
    assert_response :forbidden
    sign_out
    sign_in_as users(:rider_user)
    get admin_email_logs_path
    assert_response :forbidden
  end
end
