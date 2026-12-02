require "test_helper"

class TrainingCalendarTest < ActionDispatch::IntegrationTest
  include ActiveJob::TestHelper

  setup do
    cookies[:locale] = "en"
    @day = 10.days.from_now
    @session = TrainingSession.create!(starts_at: @day.change(hour: 17), capacity: 4, note: "Open training")
    @month = @session.starts_at.strftime("%Y-%m")
  end

  test "öffentlich sichtbar ohne Namen, mit Hinweis zum Anmelden" do
    @session.book!(riders(:ben))
    get training_calendar_path(month: @month)
    assert_response :success
    assert_select "li#training_session_#{@session.id}", /Open training/
    assert_select "li#training_session_#{@session.id}", /3 spots left/
    assert_select "a[href=?]", training_calendar_sign_in_path(month: @month)
    assert_select "body", { text: /Ben Slow/, count: 0 }
    assert_select "a[href=?]", new_calendar_session_path, count: 0
  end

  test "Zum Buchen anmelden führt nach dem Login zurück in den Kalender" do
    get training_calendar_sign_in_path(month: @month)
    assert_redirected_to new_session_path
    post session_path, params: { email_address: users(:rider_user).email_address, password: "password123" }
    follow_redirect!
    assert_redirected_to training_calendar_path(month: @month)
  end

  test "Fahrer bucht aus dem Kalender und bleibt dort" do
    sign_in_as users(:rider_user)
    post training_booking_path(@session, from: "calendar")
    assert_redirected_to training_calendar_path(month: @month)
    assert_equal 1, @session.bookings.count
    get training_calendar_path(month: @month)
    assert_select "li#training_session_#{@session.id}", /You are signed up/
  end

  test "verborgene Termine sehen nur Berechtigte, ungültiger Monat fällt auf den aktuellen" do
    @session.update!(published: false)
    get training_calendar_path(month: @month)
    assert_select "li#training_session_#{@session.id}", count: 0
    get training_calendar_path(month: "quatsch")
    assert_response :success
    sign_in_as users(:staff)
    get training_calendar_path(month: @month)
    assert_select "li#training_session_#{@session.id}"
  end

  test "ohne Berechtigung kein Eintragen" do
    get new_calendar_session_path
    assert_redirected_to new_session_path
    sign_in_as users(:rider_user)
    get new_calendar_session_path
    assert_response :forbidden
    assert_no_difference "TrainingSession.count" do
      post calendar_sessions_path, params: { training_session: { starts_at: @day } }
    end
  end

  test "Trainer trägt Termine ein und ändert nur eigene" do
    trainer = users(:helper)
    trainer.update!(trainer: true)
    sign_in_as trainer

    get training_calendar_path(month: @month)
    assert_select "a[href=?]", new_calendar_session_path
    assert_difference "TrainingSession.count", 2 do
      post calendar_sessions_path, params: { training_session: { starts_at: @day.change(hour: 10), capacity: 6 }, repeat_weeks: 1 }
    end
    own = TrainingSession.where(capacity: 6).order(:starts_at).first
    assert_equal trainer, own.created_by

    own.book!(riders(:ben))
    get calendar_session_path(own)
    assert_select "li", /Ben Slow/
    assert_select "body", { text: /ben@example.com/, count: 0 }

    patch calendar_session_path(own), params: { training_session: { note: "Juniors" } }
    assert_equal "Juniors", own.reload.note
    assert_enqueued_jobs(1, only: ActionMailer::MailDeliveryJob) { patch cancel_calendar_session_path(own) }
    assert own.reload.cancelled?

    patch calendar_session_path(@session), params: { training_session: { note: "fremd" } }
    assert_response :forbidden
    get calendar_session_path(@session)
    assert_response :forbidden
  end

  test "nur Admins vergeben den Trainer-Haken" do
    helper = users(:helper)
    sign_in_as users(:subadmin)
    patch trainer_admin_user_path(helper)
    assert_not helper.reload.trainer?

    sign_out
    sign_in_as users(:staff)
    patch trainer_admin_user_path(helper)
    assert helper.reload.trainer?
    patch trainer_admin_user_path(helper)
    assert_not helper.reload.trainer?
  end

  test "Trainingsseite verlinkt den Kalender" do
    Page.create!(slug: "training", title_de: "Training", title_en: "Training", body_de: "x", body_en: "x", published: true) unless Page.exists?(slug: "training")
    get content_page_path("training")
    assert_select "a[href=?]", training_calendar_path
  end
end
