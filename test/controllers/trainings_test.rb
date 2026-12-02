require "test_helper"

class TrainingsTest < ActionDispatch::IntegrationTest
  include ActiveJob::TestHelper

  setup do
    @rider = riders(:anna)
    @session = TrainingSession.create!(starts_at: 3.days.from_now.change(hour: 17), capacity: 1, note: "Juniors")
    cookies[:locale] = "en"
  end

  def as_rider = sign_in_as(users(:rider_user))
  def as_staff = sign_in_as(users(:staff))

  test "Ende ist standardmäßig zwei Stunden nach Beginn" do
    assert_equal @session.starts_at + 2.hours, @session.ends_at
    assert_not TrainingSession.new(starts_at: Time.current, ends_at: 1.hour.ago).valid?
  end

  test "Fahrer meldet sich an und ab" do
    as_rider
    get trainings_path
    assert_response :success
    assert_select "form[action=?] button", training_booking_path(@session), "Sign up"

    assert_difference "TrainingBooking.count", 1 do
      post training_booking_path(@session)
      post training_booking_path(@session) # doppelt klicken legt nichts Zweites an
    end
    get trainings_path
    assert_select "span", "You are signed up"
    get hub_path
    assert_select "h2", "Your training sessions"

    assert_difference "TrainingBooking.count", -1 do
      delete training_booking_path(@session)
    end
  end

  test "voll, vergangen, verborgen oder abgesagt lässt sich nicht buchen" do
    as_rider
    @session.book!(riders(:ben))
    assert_no_difference "TrainingBooking.count" do
      post training_booking_path(@session)
      assert_match "fully booked", flash[:alert]

      @session.update!(capacity: nil, starts_at: 1.hour.ago, ends_at: 1.hour.from_now)
      post training_booking_path(@session)
      assert_match "closed", flash[:alert]

      @session.update!(starts_at: 1.day.from_now, ends_at: 1.day.from_now + 2.hours)
      @session.cancel!
      post training_booking_path(@session)
      assert_match "closed", flash[:alert]
    end

    @session.update!(published: false, cancelled_at: nil)
    post training_booking_path(@session)
    assert_response :not_found
  end

  test "nach Beginn kann man sich nicht mehr abmelden" do
    as_rider
    @session.book!(@rider)
    @session.update!(starts_at: 1.hour.ago, ends_at: 1.hour.from_now)
    assert_no_difference "TrainingBooking.count" do
      delete training_booking_path(@session)
    end
  end

  test "Besucher und Helfer haben keinen Zugriff" do
    sign_in_as users(:visitor)
    get trainings_path
    assert_response :forbidden
    sign_out
    sign_in_as users(:helper)
    post training_booking_path(@session)
    assert_response :forbidden
  end

  test "Team legt Termine wöchentlich wiederholt an" do
    as_staff
    assert_difference "TrainingSession.count", 3 do
      post admin_trainings_path, params: { training_session: { starts_at: "2027-03-22T17:00", capacity: "8" }, repeat_weeks: "2" }
    end
    assert_redirected_to admin_trainings_path
    created = TrainingSession.where(capacity: 8).order(:starts_at).to_a
    # auch über die Zeitumstellung (Ende März) zur selben Ortszeit
    assert_equal [ 17, 17, 17 ], created.map { |s| s.starts_at.in_time_zone.hour }
    assert_equal [ 22, 29, 5 ], created.map { |s| s.starts_at.in_time_zone.day }
  end

  test "Team sieht Teilnehmer mit Mitgliedschaft und kann sie entfernen" do
    @rider.update!(membership: "regular", membership_until: Date.current + 30)
    booking = @session.book!(@rider)
    as_staff
    get admin_training_path(@session)
    assert_response :success
    assert_select "td", /Anna Fast/
    assert_select "td", /Regular member, valid until/

    assert_difference "TrainingBooking.count", -1 do
      delete admin_training_booking_path(@session, booking)
    end
  end

  test "Absagen schickt den Angemeldeten eine Mail in ihrer Sprache" do
    @rider.update!(locale: "de")
    @session.book!(@rider)
    as_staff
    perform_enqueued_jobs { patch cancel_admin_training_path(@session) }
    assert @session.reload.cancelled?
    mail = ActionMailer::Base.deliveries.last
    assert_equal [ @rider.email ], mail.to
    assert_match "abgesagt", mail.subject
    assert_match "hub/training", mail.text_part.body.to_s

    assert_no_enqueued_jobs(only: ActionMailer::MailDeliveryJob) { patch cancel_admin_training_path(@session) }
  end

  test "Recht 'trainings' regelt den Zugang von Subadmins" do
    sub = users(:subadmin)
    sign_in_as sub
    get admin_trainings_path
    assert_response :forbidden

    sub.update!(permissions: %w[trainings])
    get admin_trainings_path
    assert_response :success
    get admin_rider_path(@rider)
    assert_response :forbidden
  end

  test "Team pflegt die Mitgliedschaft, Fahrer können sie nicht ändern" do
    as_staff
    patch admin_rider_path(@rider), params: { rider: { membership: "supporting", membership_until: "2027-12-31", firstname: "X" } }
    @rider.reload
    assert_equal [ "supporting", Date.new(2027, 12, 31), "Anna" ], [ @rider.membership, @rider.membership_until, @rider.firstname ]
    assert_equal :active, @rider.membership_state
    assert_equal :expired, @rider.membership_state(on: Date.new(2028, 1, 1))

    patch admin_rider_path(@rider), params: { rider: { membership: "gold" } }
    assert_equal "supporting", @rider.reload.membership

    sign_out
    as_rider
    patch hub_path, params: { rider: { membership: "regular" } }
    assert_equal "supporting", @rider.reload.membership
    get profile_hub_path
    assert_select "dd", /Supporting member, valid until/
  end

  test "Aufbewahrung: Termine samt Anmeldungen nach drei Jahren gelöscht" do
    old = TrainingSession.create!(starts_at: 4.years.ago)
    old.bookings.create!(rider: @rider)
    DataRetentionJob.perform_now
    assert_not TrainingSession.exists?(old.id)
    assert TrainingSession.exists?(@session.id)
  end
end
