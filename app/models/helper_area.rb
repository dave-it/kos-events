# Bereich der Helfer-Positionen (Organisation, Sicherheit, Registrierung, Training, Zeitläufe, Rennen, Stream, Publikum).
class HelperArea < ApplicationRecord
  has_many :positions, -> { order(:position, :name) }, class_name: "HelperPosition", dependent: :restrict_with_error

  validates :name, presence: true, uniqueness: true

  scope :ordered, -> { order(:position, :name) }
end
