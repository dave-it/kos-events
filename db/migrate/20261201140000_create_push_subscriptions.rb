# Push-Benachrichtigungen: ein Eintrag je Gerät, dazu die Einstellungen je Konto,
# welche Mitteilungen per Push und/oder E-Mail kommen.
class CreatePushSubscriptions < ActiveRecord::Migration[8.1]
  def change
    create_table :push_subscriptions do |t|
      t.references :user, null: false, foreign_key: true
      t.text :endpoint, null: false
      t.string :p256dh, null: false
      t.string :auth, null: false
      t.string :user_agent
      t.datetime :last_sent_at
      t.timestamps
    end
    add_index :push_subscriptions, :endpoint, unique: true

    # Ankündigungen = Kanäle, in denen nur Organisatoren schreiben. Chat = alle übrigen Kanäle.
    add_column :users, :notify_announcements_push, :boolean, null: false, default: true
    add_column :users, :notify_announcements_email, :boolean, null: false, default: true
    add_column :users, :notify_chat_push, :boolean, null: false, default: true
    add_column :users, :notify_chat_email, :boolean, null: false, default: false

    # Wann zuletzt eine Benachrichtigungs-Mail für diesen Kanal ging (Drosselung).
    add_column :chat_reads, :emailed_at, :datetime
  end
end
