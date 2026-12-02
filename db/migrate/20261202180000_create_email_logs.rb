# Protokoll der versendeten E-Mails: Empfänger, Betreff, Art, Ergebnis. Kein Inhalt (enthält Zugangslinks).
class CreateEmailLogs < ActiveRecord::Migration[8.1]
  def change
    create_table :email_logs do |t|
      t.string :recipient, null: false
      t.string :subject
      t.string :kind, null: false # z. B. "invitation#welcome"
      t.string :status, null: false, default: "sent"
      t.string :error
      t.string :message_id
      t.datetime :created_at, null: false
    end
    add_index :email_logs, :created_at
    add_index :email_logs, :recipient
  end
end
