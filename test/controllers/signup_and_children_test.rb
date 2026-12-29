require "test_helper"

class SignupAndChildrenTest < ActionDispatch::IntegrationTest
  include ActionMailer::TestHelper

  def started(seconds_ago = 30) = Signup.verifier.generate(seconds_ago.seconds.ago.to_i, purpose: :started)

  def register(email: "mama@example.com", rides: "0", birthday: "1985-05-05")
    patch confirm_signup_path(Signup.token_for(email)), params: {
      firstname: "Maria", lastname: "Muster", birthday: birthday, rides: rides, password: "password123", password_confirmation: "password123" }
  end

  test "Formular verschickt nur den Bestätigungslink, Bots bekommen nichts" do
    assert_enqueued_emails(1) { post signup_path, params: { email: "Neu@Example.com", started: started } }
    assert_no_enqueued_emails do
      post signup_path, params: { email: "bot@example.com", started: started, website: "spam" }
      post signup_path, params: { email: "bot2@example.com" }
    end
    assert_not User.exists?(email_address: "neu@example.com")
  end

  test "Elternkonto ohne eigenes Profil: Kind anlegen, dafür buchen, ohne Chat bis zur Freischaltung" do
    register
    assert_redirected_to new_child_path
    user = User.find_by!(email_address: "mama@example.com")
    assert user.approval_pending?
    assert_nil user.rider
    get new_child_path
    assert_response :success
    get hub_path
    assert_redirected_to new_child_path

    child = { firstname: "Kim", lastname: "Muster", birthday: 10.years.ago.to_date.iso8601 }
    post children_path, params: { rider: child }
    assert_response :unprocessable_entity
    post children_path, params: { rider: child, guardian_confirmed: "1" }
    assert_redirected_to hub_path
    kim = user.children.reload.sole
    assert_nil kim.email
    assert_equal "mama@example.com", kim.contact_email
    assert_equal "Maria Muster", Contact.find_by!(user_id: user.id).name

    [ hub_path, profile_hub_path, edit_hub_path, trainings_path, training_calendar_path ].each do |path|
      get path
      assert_response :success, path
    end
    session = TrainingSession.create!(starts_at: 3.days.from_now)
    post training_booking_path(session, for: kim.id)
    assert_equal [ kim ], session.riders.to_a

    assert_not user.app_user?
    assert_empty ChatRoom.readable_by(user)
    get chat_rooms_path
    assert_response :forbidden

    sign_in_as users(:staff)
    get admin_users_path
    assert_match "Kim Muster", response.body
    patch approve_admin_user_path(user)
    assert user.reload.app_user?
  end

  test "selbst fahren legt ein eigenes Profil an, Minderjährige dürfen kein Konto anlegen" do
    register(email: "teen@example.com", birthday: 15.years.ago.to_date.iso8601)
    assert_response :unprocessable_entity
    register(email: "fahrer@example.com", rides: "1")
    assert_redirected_to hub_path
    assert_equal "fahrer@example.com", User.find_by!(email_address: "fahrer@example.com").rider.email
  end

  test "Erwachsene Kinder und fremde Profile gehen nicht" do
    register
    post children_path, params: { rider: { firstname: "Alt", lastname: "Muster", birthday: "1990-01-01" }, guardian_confirmed: "1" }
    assert_response :unprocessable_entity
    post children_path, params: { rider: { firstname: "Kim", lastname: "Muster", birthday: 9.years.ago.to_date.iso8601 }, guardian_confirmed: "1" }
    get profile_hub_path(for: riders(:anna).id)
    assert_response :success
    assert_no_match "Anna Fast", response.body
  end
end
