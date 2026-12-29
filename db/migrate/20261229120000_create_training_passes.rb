class CreateTrainingPasses < ActiveRecord::Migration[8.1]
  def change
    create_table :training_passes do |t|
      t.references :rider, null: false, foreign_key: true
      t.string :kind, null: false
      t.string :tier, null: false
      t.integer :amount_cents, null: false
      t.integer :credits # leer = Saisonkarte (unbegrenzt)
      t.date :valid_until
      t.bigint :requested_session_id # Termin, der nach der Zahlung gleich gebucht wird
      t.string :stripe_session_id
      t.string :stripe_payment_intent
      t.datetime :paid_at
      t.datetime :refunded_at
      t.timestamps
      t.index :stripe_session_id, unique: true
      t.index :stripe_payment_intent
    end
    add_reference :training_bookings, :training_pass, foreign_key: { on_delete: :nullify }
  end
end
