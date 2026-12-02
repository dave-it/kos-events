# Für Fahrer- und Helferprofile: hält den gemeinsamen Kontakt aktuell.
module HasContact
  extend ActiveSupport::Concern

  included do
    belongs_to :contact, optional: true
    after_save { Contact.attach!(self) }
    after_destroy { Contact.find_by(id: contact_id)&.destroy_if_orphaned }
  end
end
