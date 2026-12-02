# Konten mit dem Haken "Trainer" dürfen im Kalender Trainingstermine eintragen (egal welche Rolle).
class AddTrainers < ActiveRecord::Migration[8.1]
  def change
    add_column :users, :trainer, :boolean, null: false, default: false
    add_reference :training_sessions, :created_by, foreign_key: { to_table: :users, on_delete: :nullify }
  end
end
