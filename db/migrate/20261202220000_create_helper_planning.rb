# Helfer-Planung: Bereiche und Positionen (Vorlagen), Kontakte (auch ohne Konto), Rückmeldungen pro Event
# und die Besetzung der Positionen pro Event.
class CreateHelperPlanning < ActiveRecord::Migration[8.1]
  def change
    create_table :helper_areas do |t|
      t.string :name, null: false
      t.integer :position, null: false, default: 0
      t.timestamps
    end
    add_index :helper_areas, :name, unique: true

    create_table :helper_positions do |t|
      t.references :helper_area, null: false, foreign_key: true
      t.string :name, null: false
      t.string :section # Ort auf der Strecke, z. B. Haus, Start, Ziel
      t.text :description
      t.text :starter_pack # was der Helfer ausgehändigt bekommt, eine Zeile je Gegenstand
      t.text :equipment # was für die Position mitzubringen oder bereitzustellen ist
      t.string :default_day # friday, saturday, both
      t.string :default_meeting_time # "HH:MM"
      t.integer :position, null: false, default: 0
      t.boolean :active, null: false, default: true
      t.string :legacy_title
      t.timestamps
    end
    add_index :helper_positions, :legacy_title, unique: true, where: "legacy_title IS NOT NULL"

    create_table :helper_contacts do |t|
      t.string :title
      t.string :first_name
      t.string :last_name
      t.string :phone
      t.string :email
      t.string :category
      t.string :own_crampons, null: false, default: "unknown"
      t.string :crampon_size
      t.text :notes
      t.boolean :needs_review, null: false, default: false
      t.references :user, foreign_key: true
      t.timestamps
    end
    add_index :helper_contacts, "lower(email)", unique: true, where: "email IS NOT NULL", name: "index_helper_contacts_on_lower_email"

    create_table :helper_participations do |t|
      t.references :event, null: false, foreign_key: true
      t.references :helper_contact, null: false, foreign_key: true
      t.string :request_status, null: false, default: "open"
      t.string :friday_status
      t.string :saturday_status
      t.text :notes
      t.references :contacted_by, foreign_key: { to_table: :users }
      t.timestamps
    end
    add_index :helper_participations, %i[event_id helper_contact_id], unique: true

    create_table :helper_assignments do |t|
      t.references :event, null: false, foreign_key: true
      t.references :helper_position, null: false, foreign_key: true
      t.references :helper_contact, foreign_key: true
      t.string :day
      t.datetime :meeting_at
      t.string :meeting_point
      t.text :notes
      t.timestamps
    end
    add_index :helper_assignments, %i[event_id helper_position_id]
  end
end
