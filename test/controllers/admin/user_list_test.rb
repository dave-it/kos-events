require "test_helper"

class Admin::UserListTest < ActionDispatch::IntegrationTest
  setup do
    cookies[:locale] = "en"
    @rider = users(:rider_user)
    @helper = users(:helper)
  end

  def emails = css_select("#users tbody tr td:nth-child(2)").map { |td| td.text.strip }
  def row(user) = css_select("#users tbody tr").find { |tr| tr.text.include?(user.email_address) }

  test "Admin sieht alle Konten mit letzter Anmeldung und Push" do
    @rider.update!(last_sign_in_at: Time.zone.local(2026, 11, 30, 18, 15))
    @rider.push_subscriptions.create!(endpoint: "https://push.example.com/a", p256dh: "k", auth: "a")
    sign_in_as users(:staff)
    get admin_users_path

    assert_response :success
    assert_equal User.pluck(:email_address).sort, emails.sort
    assert_match "30 Nov 18:15", row(@rider).text
    assert_match "On (1 device)", row(@rider).text
    assert_match "Never", row(@helper).text
    assert_match "Off", row(@helper).text
  end

  test "nach Rolle filtern und suchen" do
    sign_in_as users(:staff)
    get admin_users_path(role: "rider")
    assert_equal [ @rider.email_address ], emails

    get admin_users_path(q: "HELFER@")
    assert_equal [ @helper.email_address ], emails
  end

  test "Anmelden merkt sich den Zeitpunkt" do
    assert_nil users(:staff).last_sign_in_at
    post session_path, params: { email_address: users(:staff).email_address, password: "password123" }
    assert_in_delta Time.current, users(:staff).reload.last_sign_in_at, 5.seconds
  end

  test "Subadmin mit Fahrer-Recht sieht nur Fahrer und kann weder einladen noch entziehen" do
    users(:subadmin).update!(permissions: %w[riders])
    sign_in_as users(:subadmin)
    get admin_users_path(role: "staff")

    assert_response :success
    assert_equal [ @rider.email_address ], emails
    assert_select "a[href=?]", new_admin_user_path, count: 0
    assert_select "#users form", count: 0
    get new_admin_user_path
    assert_response :forbidden
    delete admin_user_path(@rider)
    assert_response :not_found
    assert User.exists?(@rider.id)
  end

  test "Admin entzieht einem Fahrer den Zugang, das Profil bleibt" do
    rider = @rider.rider
    sign_in_as users(:staff)
    assert_difference "User.count", -1 do
      delete admin_user_path(@rider)
    end
    assert_nil rider.reload.user_id
  end
end
