# Zeitpunkt der letzten Anmeldung für die User-Liste. Vorhandene Konten bekommen den Wert
# aus ihren noch gespeicherten Anmeldungen.
class AddLastSignInToUsers < ActiveRecord::Migration[8.1]
  def up
    add_column :users, :last_sign_in_at, :datetime
    execute "UPDATE users SET last_sign_in_at = (SELECT MAX(created_at) FROM sessions WHERE sessions.user_id = users.id)"
  end

  def down
    remove_column :users, :last_sign_in_at
  end
end
