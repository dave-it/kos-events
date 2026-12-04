require "test_helper"

class RouterWifiAccountsTest < ActionDispatch::IntegrationTest
  TOKEN = "t" * 40

  setup do
    @before = ENV["WIFI_SYNC_TOKEN"]
    ENV["WIFI_SYNC_TOKEN"] = TOKEN
    @rider = users(:rider_user)
    @rider.issue_wifi_access!
  end

  teardown { ENV["WIFI_SYNC_TOKEN"] = @before }

  test "the router gets exactly the issued accounts" do
    get router_wifi_accounts_path, headers: bearer(TOKEN)
    assert_response :success
    assert_equal "no-store", response.headers["Cache-Control"]
    assert_equal [ { "id" => @rider.id, "username" => @rider.wifi_username, "password" => @rider.wifi_password } ],
                 response.parsed_body["accounts"]
  end

  test "a revoked account disappears" do
    @rider.revoke_wifi_access!
    get router_wifi_accounts_path, headers: bearer(TOKEN)
    assert_equal [], response.parsed_body["accounts"]
  end

  test "a missing or wrong token gets nothing" do
    [ {}, bearer("x" * 40), bearer("") ].each do |headers|
      get router_wifi_accounts_path, headers: headers
      assert_response :unauthorized
      assert_not_includes response.body, @rider.wifi_password
    end
  end

  test "a signed in admin without token gets nothing" do
    sign_in_as users(:staff)
    get router_wifi_accounts_path
    assert_response :unauthorized
  end

  test "off without a long enough token" do
    [ nil, "", "short" ].each do |value|
      ENV["WIFI_SYNC_TOKEN"] = value
      get router_wifi_accounts_path, headers: bearer(value.to_s)
      assert_response :not_found
    end
  end

  private
    def bearer(token) = { "Authorization" => "Bearer #{token}" }
end
