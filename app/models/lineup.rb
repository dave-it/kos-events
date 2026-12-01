require "csv"

# Aufstellung eines Events für die Verwaltung: alle Anmeldungen oder die einer Kategorie,
# mit Zählern und CSV-Export. Ohne Kategorie (nil) sind alle Kategorien gemeint.
class Lineup
  Stats = Data.define(:total, :checked_in, :fee_paid, :waiver, :licensed) do
    def pending = total - checked_in
  end

  attr_reader :event, :category, :categories

  def initialize(event, category_id = nil)
    @event = event
    @categories = event.categories.to_a
    @category = categories.find { |c| c.id.to_s == category_id.to_s }
  end

  def all? = category.nil?

  def registrations
    @registrations ||= begin
      scope = event.registrations.includes(:rider, :category)
      scope = scope.where(category_id: category.id) if category
      order = categories.each_with_index.to_h { |c, i| [ c.id, i ] }
      scope.sort_by { |r| [ order[r.category_id], r.start_number || Float::INFINITY, r.rider.lastname.downcase, r.rider.firstname.downcase ] }
    end
  end

  def counts_by_category
    @counts_by_category ||= event.registrations.group(:category_id).count
  end

  def total_count = counts_by_category.values.sum

  def stats
    regs = registrations
    Stats.new(total: regs.size, checked_in: regs.count(&:checked_in?), fee_paid: regs.count(&:fee_paid?),
              waiver: regs.count(&:waiver_signed?), licensed: regs.count(&:licensed?))
  end

  # Fahrer des Events, die noch in keiner Kategorie angemeldet sind, für das Auswahlfeld.
  def available_riders
    Rider.where.not(id: event.registrations.select(:rider_id)).order(:lastname, :firstname)
  end

  def to_csv
    CSV.generate do |csv|
      csv << %w[category number firstname lastname nation atsx_code checked_in fee_paid waiver licence wr_rank wc_rank]
      registrations.each do |r|
        csv << [ r.category.name, r.start_number, r.rider.firstname, r.rider.lastname, r.rider.nation, r.rider.atsx_code,
                 yes_no(r.checked_in?), yes_no(r.fee_paid?), yes_no(r.waiver_signed?), r.license_label, r.wr_rank, r.wc_rank ]
      end
    end
  end

  private
    def yes_no(value) = value ? "yes" : "no"
end
