# Kinderprofile hängen am Konto einer erziehungsberechtigten Person und brauchen keine eigene E-Mail-Adresse.
# Selbst registrierte Konten sind bis zur Freischaltung ohne Chat und App-Infos.
class AddGuardiansAndSignup < ActiveRecord::Migration[8.1]
  def change
    add_reference :riders, :guardian_user, foreign_key: { to_table: :users, on_delete: :nullify }
    change_column_null :riders, :email, true
    add_column :users, :approval_pending, :boolean, default: false, null: false
  end
end
