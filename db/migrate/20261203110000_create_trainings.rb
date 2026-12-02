# Trainingstermine auf der Strecke und die Anmeldungen der Fahrer dazu.
class CreateTrainings < ActiveRecord::Migration[8.1]
  def change
    create_table :training_sessions do |t|
      t.datetime :starts_at, null: false
      t.datetime :ends_at, null: false
      t.integer :capacity
      t.string :note
      t.boolean :published, null: false, default: true
      t.datetime :cancelled_at
      t.timestamps
    end
    add_index :training_sessions, :starts_at

    create_table :training_bookings do |t|
      t.references :training_session, null: false, foreign_key: true
      t.references :rider, null: false, foreign_key: true
      t.timestamps
    end
    add_index :training_bookings, %i[training_session_id rider_id], unique: true
  end
end
