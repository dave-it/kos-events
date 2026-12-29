# Zahlungsunterlagen bleiben erhalten, auch wenn das Fahrerprofil gelöscht wird; dazu der Zeitpunkt der Zustimmung.
class KeepTrainingPasses < ActiveRecord::Migration[8.1]
  def change
    change_column_null :training_passes, :rider_id, true
    add_column :training_passes, :terms_accepted_at, :datetime
  end
end
