require "test_helper"

class PushDeliveryJobTest < ActiveJob::TestCase
  setup do
    @subscription = users(:rider_user).push_subscriptions.create!(endpoint: "https://push.example.com/anna", p256dh: "k", auth: "a")
    @payload = { title: "Fahrer-Chat", body: "Hallo", tag: "room-1", url: "/chat/1" }
  end

  test "verschickt die Nachricht mit VAPID und merkt sich den Zeitpunkt" do
    sent = nil
    with_web_push(->(**args) { sent = args }) { PushDeliveryJob.perform_now(@subscription, @payload) }

    assert_equal "https://push.example.com/anna", sent[:endpoint]
    assert_equal "Hallo", JSON.parse(sent[:message])["body"]
    assert_equal Push.public_key, sent[:vapid][:public_key]
    assert @subscription.reload.last_sent_at
  end

  test "abgelaufenes Gerät wird gelöscht" do
    response = Struct.new(:body).new("gone")
    gone = ->(**) { raise WebPush::ExpiredSubscription.new(response, "push.example.com") }
    with_web_push(gone) { PushDeliveryJob.perform_now(@subscription, @payload) }

    assert_not PushSubscription.exists?(@subscription.id)
  end

  test "ohne Schlüssel wird nichts gesendet" do
    key = ENV.delete("VAPID_PRIVATE_KEY")
    begin
      assert_not Push.enabled?
      assert_nothing_raised { PushDeliveryJob.perform_now(@subscription, @payload) }
    ensure
      ENV["VAPID_PRIVATE_KEY"] = key
    end
  end

  private
    # Ersetzt den Versand, damit nie wirklich etwas rausgeht (minitest 6 bringt keine Mocks mehr mit).
    def with_web_push(handler)
      original = WebPush.method(:payload_send)
      WebPush.define_singleton_method(:payload_send) { |**args| handler.call(**args) }
      yield
    ensure
      WebPush.define_singleton_method(:payload_send, original)
    end
end
