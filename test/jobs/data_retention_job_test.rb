require "test_helper"

class DataRetentionJobTest < ActiveJob::TestCase
  test "löscht Nachrichten, Anmeldungen und offene Einladungen nach 12 Monaten" do
    room = chat_rooms(:riders)
    old_message = room.messages.create!(user: users(:staff), body: "alt", created_at: 13.months.ago)
    new_message = room.messages.create!(user: users(:staff), body: "neu", created_at: 11.months.ago)
    old_session = users(:staff).sessions.create!(created_at: 13.months.ago)
    new_session = users(:staff).sessions.create!(created_at: 1.day.ago)
    invitations(:expired).update_columns(created_at: 13.months.ago)

    DataRetentionJob.perform_now

    assert_not ChatMessage.exists?(old_message.id)
    assert ChatMessage.exists?(new_message.id)
    assert_not Session.exists?(old_session.id)
    assert Session.exists?(new_session.id)
    assert_not Invitation.exists?(invitations(:expired).id)
    assert Invitation.exists?(invitations(:pending).id)
  end

  test "ist täglich eingeplant" do
    config = YAML.safe_load_file(Rails.root.join("config/recurring.yml"))
    assert_equal "DataRetentionJob", config.dig("production", "data_retention", "class")
    require "fugit"
    assert_kind_of ::Fugit::Cron, ::Fugit.parse(config.dig("production", "data_retention", "schedule"))
  end
end
