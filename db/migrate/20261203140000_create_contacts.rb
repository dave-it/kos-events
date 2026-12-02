# Gemeinsame Kontakte: Eine Person ist ein Kontakt, mit Fahrerprofil, Helferprofil, beidem oder keinem
# (nur Verwaltung). Bestehende Fahrer und Helferkontakte werden übernommen; gleiche E-Mail-Adressen
# werden dabei zusammengeführt, gleiche Namen nur zur Prüfung vorgeschlagen.
class CreateContacts < ActiveRecord::Migration[8.1]
  def up
    create_table :contacts do |t|
      t.string :first_name
      t.string :last_name
      t.string :title
      t.string :email
      t.string :phone
      t.text :note
      t.references :user, foreign_key: { on_delete: :nullify }, index: { unique: true }
      t.timestamps
    end
    add_index :contacts, "lower(email)", unique: true, where: "email IS NOT NULL", name: "index_contacts_on_lower_email"

    add_reference :riders, :contact, foreign_key: { on_delete: :nullify }, index: { unique: true }
    add_reference :helper_contacts, :contact, foreign_key: { on_delete: :nullify }, index: { unique: true }

    # Paare, die das Team als "nicht dieselbe Person" markiert hat.
    create_table :contact_distinct_pairs do |t|
      t.references :first, null: false, foreign_key: { to_table: :contacts, on_delete: :cascade }
      t.references :second, null: false, foreign_key: { to_table: :contacts, on_delete: :cascade }
      t.timestamps
    end
    add_index :contact_distinct_pairs, %i[first_id second_id], unique: true

    say_with_time "Kontakte aus Fahrern und Helfern anlegen" do
      [ Contact, Rider, HelperContact ].each(&:reset_column_information)
      Rider.order(:id).find_each { |rider| Contact.attach!(rider) }
      HelperContact.order(:id).find_each { |helper| Contact.attach!(helper) }
      Contact.count
    end
  end

  def down
    drop_table :contact_distinct_pairs
    remove_reference :riders, :contact, foreign_key: true
    remove_reference :helper_contacts, :contact, foreign_key: true
    drop_table :contacts
  end
end
