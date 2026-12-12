# Gegenstand im Inventar (z. B. Steigeisen Größe 42, Funkgerät) mit Stückzahl am Lagerort Winterleiten.
# Mit den Positions-Vorlagen (Starterpaket und Ausrüstung) abgeglichen wird über den Namen (siehe InventoryCheck).
class InventoryItem < ApplicationRecord
  normalizes :name, :size, :location, with: ->(value) { value.to_s.squish.presence }
  normalizes :notes, with: ->(value) { value.to_s.strip.presence }

  validates :name, presence: true
  validates :location, presence: true
  validates :quantity, numericality: { only_integer: true, greater_than_or_equal_to: 0 }
  validate :unique_per_size

  scope :ordered, -> { order(Arel.sql("LOWER(name)"), Arel.sql("LOWER(COALESCE(size, ''))")) }

  # Vergleichsschlüssel: Groß- und Kleinschreibung und Leerzeichen spielen keine Rolle.
  def self.key(text) = text.to_s.squish.downcase
  def key = self.class.key(name)
  def crampons? = key.start_with?("steigeisen")

  private
    # Gegenstand und Größe nur einmal, ohne Rücksicht auf Groß- und Kleinschreibung.
    def unique_per_size
      return if name.blank?

      taken = InventoryItem.where.not(id: id).where("LOWER(name) = ? AND LOWER(COALESCE(size, '')) = ?", key, self.class.key(size))
      errors.add(:base, :taken_per_size) if taken.exists?
    end
end
