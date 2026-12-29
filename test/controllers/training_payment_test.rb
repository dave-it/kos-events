require "test_helper"

class TrainingPaymentTest < ActionDispatch::IntegrationTest
  setup do
    ENV["STRIPE_SECRET_KEY"] = "sk_test_dummy"
    ENV["STRIPE_WEBHOOK_SECRET"] = "whsec_dummy"
    @rider = riders(:anna)
    @rider.update!(birthday: Date.new(1990, 1, 1))
    @session = TrainingSession.create!(starts_at: 3.days.from_now)
    sign_in_as users(:rider_user)
  end

  teardown { ENV.delete("STRIPE_SECRET_KEY") && ENV.delete("STRIPE_WEBHOOK_SECRET") }

  def webhook(event, secret: "whsec_dummy")
    body = event.to_json
    t = Time.current.to_i
    signature = OpenSSL::HMAC.hexdigest("SHA256", secret, "#{t}.#{body}")
    post stripe_webhook_path, params: body, headers: { "Stripe-Signature" => "t=#{t},v1=#{signature}", "Content-Type" => "application/json" }
  end

  test "Buchen ohne Guthaben führt zur Bezahlseite" do
    post training_booking_path(@session)
    assert_redirected_to new_training_pass_path(training_id: @session.id)
    follow_redirect!
    assert_response :success
    assert_match "40", response.body
    assert_equal 0, @session.bookings.count
    get trainings_path
    assert_response :success
  end

  test "ohne Zustimmung zu den Bedingungen wird nichts angelegt" do
    post training_passes_path(kind: "single", training_id: @session.id)
    assert_redirected_to new_training_pass_path(training_id: @session.id)
    assert_equal 0, TrainingPass.count
  end

  test "Zahlungsunterlagen bleiben beim Löschen des Fahrers" do
    rider = Rider.create!(firstname: "Kurz", lastname: "Da", email: "kurz@example.com", birthday: Date.new(1990, 1, 1))
    pass = TrainingPass.build_for(rider, "single").tap(&:save!)
    rider.destroy!
    assert_nil pass.reload.rider_id
  end

  test "Webhook mit gültiger Signatur bezahlt und bucht, Erstattung sperrt" do
    pass = TrainingPass.build_for(@rider, "single", session: @session)
    pass.stripe_session_id = "cs_1"
    pass.save!
    done = { type: "checkout.session.completed", data: { object: { id: "cs_1", payment_status: "paid", amount_total: 4000, payment_intent: "pi_1" } } }

    webhook(done, secret: "falsch")
    assert_response :bad_request
    assert_nil pass.reload.paid_at

    webhook(done)
    assert_response :success
    assert pass.reload.paid?
    assert_equal 1, @session.bookings.count

    webhook({ type: "charge.refunded", data: { object: { refunded: true, payment_intent: "pi_1" } } })
    assert_not pass.reload.paid?
  end

  test "Abmelden kurz vor Beginn geht bei bezahlter Buchung nicht" do
    TrainingPass.build_for(@rider, "single").tap { |p| p.paid_at = Time.current }.save!
    soon = TrainingSession.create!(starts_at: 3.hours.from_now)
    post training_booking_path(soon)
    delete training_booking_path(soon)
    assert_equal 1, soon.bookings.count
  end

  test "ohne Stripe-Schlüssel wird wie bisher gebucht" do
    ENV.delete("STRIPE_SECRET_KEY")
    post training_booking_path(@session)
    assert_equal 1, @session.bookings.count
  end
end
