# Untergruppen im Chat (z. B. Videoteam, sportliche Helfer): Ein eingeschränkter Kanal ist nur für
# ausgewählte Mitglieder sichtbar. Einladungen können Gruppen gleich mitgeben.
class AddChatGroups < ActiveRecord::Migration[8.1]
  def change
    add_column :chat_rooms, :restricted, :boolean, default: false, null: false

    create_table :chat_memberships do |t|
      t.references :chat_room, null: false, foreign_key: true
      t.references :user, null: false, foreign_key: true
      t.timestamps
    end
    add_index :chat_memberships, %i[chat_room_id user_id], unique: true

    add_column :invitations, :chat_room_ids, :integer, array: true, default: [], null: false
  end
end
