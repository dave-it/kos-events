require "test_helper"

class Admin::PushOverviewTest < ActionDispatch::IntegrationTest
  setup { sign_in_as users(:staff) }

  test "Fahrerliste zeigt, wer Push aktiviert hat" do
    users(:rider_user).push_subscriptions.create!(endpoint: "https://push.example.com/a1", p256dh: "k", auth: "a")
    users(:rider_user).push_subscriptions.create!(endpoint: "https://push.example.com/a2", p256dh: "k", auth: "a")

    get admin_riders_path
    assert_response :success
    assert_select "tr", text: /Anna Fast.*✓ 2/m
    assert_select "tr", text: /Ben Slow.*–/m
    assert_match "1 von 1", response.body
  end

  test "Fahrerdetail nennt die Zahl der Geräte" do
    get admin_rider_path(riders(:anna))
    assert_match "Aus", response.body

    users(:rider_user).push_subscriptions.create!(endpoint: "https://push.example.com/a1", p256dh: "k", auth: "a")
    get admin_rider_path(riders(:anna))
    assert_match "An, 1 Gerät", response.body
  end

  test "User-Liste hat eine Push-Spalte" do
    users(:staff).push_subscriptions.create!(endpoint: "https://push.example.com/s1", p256dh: "k", auth: "a")
    get admin_users_path
    assert_select "#users td", text: /Ein \(1 Gerät\)|On \(1 device\)/
  end
end
