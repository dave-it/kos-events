require "test_helper"

class PushSubscriptionTest < ActiveSupport::TestCase
  def build(endpoint = "https://push.example.com/abc")
    PushSubscription.new(user: users(:rider_user), endpoint: endpoint, p256dh: "key", auth: "secret")
  end

  test "gültiges Gerät wird gespeichert" do
    assert build.save
  end

  test "Adresse muss https sein" do
    assert_not build("http://push.example.com/abc").valid?
    assert_not build("kein link").valid?
    assert_not build("").valid?
  end

  test "dieselbe Adresse gibt es nur einmal" do
    build.save!
    assert_not build.valid?
  end

  test "Einstellungen pro Art und Kanal" do
    user = users(:rider_user)
    assert user.wants?(:announcements, :push)
    assert user.wants?(:announcements, :email)
    assert user.wants?(:chat, :push)
    assert_not user.wants?(:chat, :email)
  end

  test "Sprache für Benachrichtigungen kommt vom Fahrerprofil" do
    assert_equal "de", users(:rider_user).notification_locale
    assert_equal I18n.default_locale, users(:staff).notification_locale
  end
end
