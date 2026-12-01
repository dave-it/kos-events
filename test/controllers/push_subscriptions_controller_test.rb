require "test_helper"

class PushSubscriptionsControllerTest < ActionDispatch::IntegrationTest
  include ActiveJob::TestHelper

  def subscription_params(endpoint = "https://push.example.com/phone-1")
    { endpoint: endpoint, keys: { p256dh: "BPublicKey", auth: "secret" } }
  end

  test "Gerät anmelden" do
    sign_in_as users(:rider_user)

    assert_difference "PushSubscription.count", 1 do
      post push_subscription_path, params: subscription_params, as: :json
    end
    assert_response :no_content
    assert_equal users(:rider_user), PushSubscription.find_by!(endpoint: "https://push.example.com/phone-1").user
  end

  test "dasselbe Gerät erneut melden legt keinen zweiten Eintrag an und wechselt den Besitzer" do
    sign_in_as users(:rider_user)
    post push_subscription_path, params: subscription_params, as: :json

    sign_in_as users(:staff)
    assert_no_difference "PushSubscription.count" do
      post push_subscription_path, params: subscription_params, as: :json
    end
    assert_equal users(:staff), PushSubscription.last.user
  end

  test "ungültige Adresse wird abgelehnt" do
    sign_in_as users(:rider_user)
    post push_subscription_path, params: subscription_params("http://push.example.com/x"), as: :json
    assert_response :unprocessable_entity
  end

  test "Gerät abmelden betrifft nur eigene Geräte" do
    users(:staff).push_subscriptions.create!(endpoint: "https://push.example.com/staff", p256dh: "k", auth: "a")
    users(:rider_user).push_subscriptions.create!(endpoint: "https://push.example.com/anna", p256dh: "k", auth: "a")
    sign_in_as users(:rider_user)

    delete push_subscription_path, params: { endpoint: "https://push.example.com/staff" }, as: :json
    assert PushSubscription.exists?(endpoint: "https://push.example.com/staff")

    delete push_subscription_path, params: { endpoint: "https://push.example.com/anna" }, as: :json
    assert_response :no_content
    assert_not PushSubscription.exists?(endpoint: "https://push.example.com/anna")
  end

  test "Test-Nachricht geht an die eigenen Geräte" do
    users(:rider_user).push_subscriptions.create!(endpoint: "https://push.example.com/anna", p256dh: "k", auth: "a")
    sign_in_as users(:rider_user)

    assert_enqueued_jobs 1, only: PushDeliveryJob do
      post test_push_subscription_path, as: :json
    end
    assert_response :no_content
  end

  test "Besucher und Gäste ohne Anmeldung kommen nicht durch" do
    sign_in_as users(:visitor)
    post push_subscription_path, params: subscription_params, as: :json
    assert_response :forbidden

    sign_out
    post push_subscription_path, params: subscription_params, as: :json
    assert_redirected_to new_session_path
  end
end
