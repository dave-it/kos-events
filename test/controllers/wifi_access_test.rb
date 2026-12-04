require "test_helper"

class WifiAccessTest < ActionDispatch::IntegrationTest
  setup do
    @staff = users(:staff)
    @rider = users(:rider_user)
  end

  test "admin creates, renews and removes an access" do
    sign_in_as @staff
    post admin_user_wifi_access_path(@rider)
    assert_redirected_to admin_user_wifi_access_path(@rider)
    first = @rider.reload.wifi_password
    assert_equal "anna@example.com", @rider.wifi_username
    assert_match(/\A[a-z2-9]{4}-[a-z2-9]{4}-[a-z2-9]{4}\z/, first)

    get admin_user_wifi_access_path(@rider)
    assert_response :success
    assert_includes response.body, first
    assert_equal "no-store", response.headers["Cache-Control"]

    post admin_user_wifi_access_path(@rider)
    assert_not_equal first, @rider.reload.wifi_password

    delete admin_user_wifi_access_path(@rider)
    assert_not @rider.reload.wifi?
  end

  test "the password is stored encrypted" do
    @rider.issue_wifi_access!
    stored = User.connection.select_value("SELECT wifi_password FROM users WHERE id = #{@rider.id}")
    assert_not_includes stored, @rider.wifi_password
  end

  test "addresses the router cannot take get another username" do
    @rider.update!(email_address: "anna+ski@example.com")
    @rider.issue_wifi_access!
    assert_equal "ica-#{@rider.id}", @rider.wifi_username
  end

  test "only admins manage access" do
    [ users(:subadmin), @rider ].each do |user|
      sign_in_as user
      post admin_user_wifi_access_path(@rider)
      assert_response :forbidden
      get admin_user_wifi_access_path(@rider)
      assert_response :forbidden
    end
    assert_not @rider.reload.wifi?
  end

  test "a user sees only the own access" do
    @rider.issue_wifi_access!
    sign_in_as @rider
    get wifi_path
    assert_response :success
    assert_select "#wifi-password", @rider.wifi_password
    assert_equal "no-store", response.headers["Cache-Control"]

    sign_in_as users(:helper)
    get wifi_path
    assert_response :not_found
  end

  test "sign in is required" do
    get wifi_path
    assert_redirected_to new_session_path
  end

  test "the hub shows the card only with an access" do
    Rider.first.update!(user: @rider) unless @rider.rider
    sign_in_as @rider
    get hub_path
    assert_select "#wifi-card", 0
    @rider.issue_wifi_access!
    get hub_path
    assert_select "#wifi-card", 1
  end
end
