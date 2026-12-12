# Position als Vorlage (z. B. "Streckenposten Ziel"): Beschreibung, Starterpaket, Ausrüstung und der
# übliche Tag samt Treffzeit. Pro Event wird sie über HelperAssignment besetzt.
class HelperPosition < ApplicationRecord
  DAYS = %w[friday saturday both].freeze

  belongs_to :area, class_name: "HelperArea", foreign_key: :helper_area_id, inverse_of: :positions
  has_many :assignments, class_name: "HelperAssignment", dependent: :restrict_with_error

  normalizes :default_meeting_time, with: ->(time) { time.to_s.strip.presence }

  validates :name, presence: true
  validates :default_day, inclusion: { in: DAYS }, allow_nil: true
  validates :default_meeting_time, format: { with: /\A([01]\d|2[0-3]):[0-5]\d\z/ }, allow_nil: true

  scope :active, -> { where(active: true) }
  scope :ordered, -> { joins(:area).order("helper_areas.position, helper_areas.name, helper_positions.position, helper_positions.name") }

  def title = [ section, name ].compact_blank.join(" · ")
  def starter_items = lines(starter_pack)
  def equipment_items = lines(equipment)

  # Benötigte Gegenstände je Person aus Starterpaket und Ausrüstung: { "Steigeisen" => 1, "Bleistift" => 2 }.
  # Zeilen wie "2 x Bleistift" zählen mehrfach, sonst einmal.
  def needs
    (starter_items + equipment_items).each_with_object(Hash.new(0)) do |line, needs|
      match = line.match(/\A(\d+)\s*x\s*(.+)\z/i)
      name = (match ? match[2] : line).sub(/[,;]\z/, "").squish
      needs[name] += match ? match[1].to_i : 1 if name.present?
    end
  end

  private
    def lines(text) = text.to_s.lines.map(&:strip).compact_blank
end
