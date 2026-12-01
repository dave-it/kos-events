require "test_helper"

class NotificationSettingsControllerTest < ActionDispatch::IntegrationTest
  setup { sign_in_as users(:rider_user) }

  test "Einstellungen zeigen Gerät und alle Schalter" do
    get notification_settings_path
    assert_response :success
    assert_select "[data-controller=push][data-push-enabled-value=true]"
    %w[announcements chat].product(%w[push email]).each do |category, channel|
      assert_select "input[type=checkbox][name='user[notify_#{category}_#{channel}]']"
    end
    assert_select "input[name='user[notify_chat_email]']:not([checked])"
    assert_select "input[name='user[notify_announcements_push]'][checked]"
  end

  test "Einstellungen speichern" do
    patch notification_settings_path, params: { user: {
      notify_announcements_push: "0", notify_announcements_email: "1", notify_chat_push: "1", notify_chat_email: "1"
    } }
    assert_redirected_to notification_settings_path

    user = users(:rider_user).reload
    assert_not user.wants?(:announcements, :push)
    assert user.wants?(:announcements, :email)
    assert user.wants?(:chat, :email)
  end

  test "fremde Felder lassen sich nicht über dieses Formular ändern" do
    assert_no_changes -> { users(:rider_user).reload.role } do
      patch notification_settings_path, params: { user: { notify_chat_push: "0", role: "staff" } }
    end
  end

  test "Besucher haben keine Einstellungen" do
    sign_in_as users(:visitor)
    get notification_settings_path
    assert_response :forbidden
  end

  test "Startseite weist auf Benachrichtigungen hin, bis ein Gerät angemeldet ist" do
    get hub_path
    assert_select "a[href='#{notification_settings_path}']"

    users(:rider_user).push_subscriptions.create!(endpoint: "https://push.example.com/anna", p256dh: "k", auth: "a")
    get hub_path
    assert_select "a[href='#{notification_settings_path}']", 0
  end
end
