# Subadmins: Team-Konten mit einstellbaren Rechten (users.permissions). Einladungen können
# die Rechte gleich mitgeben (invitations.permissions).
class AddSubadminPermissions < ActiveRecord::Migration[8.1]
  def change
    add_column :users, :permissions, :string, array: true, default: [], null: false
    add_column :invitations, :permissions, :string, array: true, default: [], null: false
  end
end
