# Mitgliedschaft bei Ice Cross Austria: Art (keine, regulär, unterstützend) und Ablaufdatum. Pflegt das Team.
class AddMembershipToRiders < ActiveRecord::Migration[8.1]
  def change
    add_column :riders, :membership, :string, null: false, default: "none"
    add_column :riders, :membership_until, :date
  end
end
