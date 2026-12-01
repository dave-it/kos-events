require "test_helper"

class ChatNotificationJobTest < ActiveJob::TestCase
  include ActionMailer::TestHelper

  setup do
    @anna = users(:rider_user)
    @staff = users(:staff)
    @anna.push_subscriptions.create!(endpoint: "https://push.example.com/anna", p256dh: "k", auth: "a")
  end

  def post_message(room, author, body = "Training ist um 9 Uhr")
    message = room.messages.create!(user: author, body: body)
    clear_enqueued_jobs
    message
  end

  test "neue Nachricht stößt die Benachrichtigung an" do
    assert_enqueued_with(job: ChatNotificationJob) do
      chat_rooms(:riders).messages.create!(user: @staff, body: "Hallo")
    end
  end

  test "Push geht an Geräte der Leser, nicht an den Absender" do
    message = post_message(chat_rooms(:riders), @staff)
    @staff.push_subscriptions.create!(endpoint: "https://push.example.com/staff", p256dh: "k", auth: "a")

    assert_enqueued_jobs 1, only: PushDeliveryJob do
      ChatNotificationJob.perform_now(message)
    end
    job = enqueued_jobs.find { |j| j["job_class"] == "PushDeliveryJob" }
    payload = ActiveJob::Arguments.deserialize(job["arguments"]).last
    assert_equal "Fahrer-Chat", payload[:title]
    assert_equal "Staff: Training ist um 9 Uhr", payload[:body]
    assert_equal "/chat/#{chat_rooms(:riders).id}", payload[:url]
  end

  test "Push bleibt aus, wenn der Fahrer ihn abgeschaltet hat" do
    @anna.update!(notify_chat_push: false)
    message = post_message(chat_rooms(:riders), @staff)

    assert_no_enqueued_jobs(only: PushDeliveryJob) { ChatNotificationJob.perform_now(message) }
  end

  test "ohne Gerät und ohne Mail-Wunsch passiert nichts" do
    @anna.push_subscriptions.destroy_all
    message = post_message(chat_rooms(:riders), @staff)

    assert_no_enqueued_jobs { ChatNotificationJob.perform_now(message) }
  end

  test "Ankündigungen kommen standardmäßig auch per E-Mail" do
    message = post_message(chat_rooms(:announcements), @staff, "Startzeit geändert")

    assert_enqueued_emails 1 do
      ChatNotificationJob.perform_now(message)
    end
  end

  test "Chat per E-Mail nur auf Wunsch und höchstens alle 30 Minuten je Kanal" do
    @anna.update!(notify_chat_email: true)
    first = post_message(chat_rooms(:riders), @staff, "eins")
    second = post_message(chat_rooms(:riders), @staff, "zwei")

    assert_enqueued_emails(1) { ChatNotificationJob.perform_now(first) }
    assert_no_enqueued_emails { ChatNotificationJob.perform_now(second) }

    ChatRead.find_by!(user: @anna).update_columns(emailed_at: 31.minutes.ago)
    assert_enqueued_emails(1) { ChatNotificationJob.perform_now(second) }
  end

  test "wer gerade im Kanal liest, bekommt keine Mail" do
    @anna.update!(notify_chat_email: true)
    message = post_message(chat_rooms(:riders), @staff)
    chat_rooms(:riders).mark_read!(@anna)

    assert_no_enqueued_emails { ChatNotificationJob.perform_now(message) }
  end

  test "Helfer und Besucher ohne App-Bereich werden nicht benachrichtigt" do
    users(:visitor).push_subscriptions.create!(endpoint: "https://push.example.com/visitor", p256dh: "k", auth: "a")
    message = post_message(chat_rooms(:announcements), @staff)

    ChatNotificationJob.perform_now(message)
    targets = enqueued_jobs.select { |j| j["job_class"] == "PushDeliveryJob" }
                           .map { |j| ActiveJob::Arguments.deserialize(j["arguments"]).first.user }
    assert_equal [ @anna ], targets
  end
end
