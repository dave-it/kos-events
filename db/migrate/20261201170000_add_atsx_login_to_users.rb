# Jedes Team-Konto kann seinen eigenen ATSX-Zugang hinterlegen (Benutzername und Passwort,
# das Passwort wird verschlüsselt gespeichert).
class AddAtsxLoginToUsers < ActiveRecord::Migration[8.1]
  def change
    add_column :users, :atsx_username, :string
    add_column :users, :atsx_password, :text
  end
end
