# Einladungen (Helfer, Besucher, Team) gehen standardmäßig auf Englisch hinaus, wie bei den Fahrern.
# Bereits verschickte Einladungen bleiben unverändert.
class DefaultInvitationsToEnglish < ActiveRecord::Migration[8.1]
  def change
    change_column_default :invitations, :locale, from: "de", to: "en"
  end
end
