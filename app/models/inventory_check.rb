# Gleicht den Bedarf eines Events (Starterpaket und Ausrüstung aller Positionen im Einsatzplan) mit dem Inventar ab.
# Zugeordnet wird über den Namen des Gegenstands. Jede Position zählt einmal, auch bei "Freitag & Samstag".
# Eigene Steigeisen (Kontakt hat selbst welche) zählen nicht als Bedarf. Die Größen kommen aus den Kontakten.
class InventoryCheck
  Row = Data.define(:name, :stock, :need, :sizes) do
    def free = stock - need
    def short? = free.negative?
  end
  SizeRow = Data.define(:label, :stock, :need, :kind) do
    def free = stock && stock - need
    def short? = stock && free.negative?
  end

  attr_reader :event

  def initialize(event)
    @event = event
  end

  def assignments
    @assignments ||= event.helper_assignments.includes(:helper_contact, helper_position: :area).to_a
  end

  def items = @items ||= InventoryItem.ordered.to_a

  def rows
    @rows ||= items.group_by(&:key).map do |key, group|
      crampons = group.first.crampons?
      Row.new(name: group.first.name, stock: group.sum(&:quantity), need: demand.fetch(key, 0), sizes: crampons ? size_rows(group, key) : [])
    end
  end

  # Gegenstände, die Positionen brauchen, aber im Inventar fehlen: [["Schaufel", 6], ...]
  def unmatched
    @unmatched ||= demand.except(*items.map(&:key)).map { |key, count| [ names[key], count ] }.sort_by { |name, count| [ -count, name ] }
  end

  def short_count = rows.count(&:short?)

  private
    # Bedarf nach Namensschlüssel: { "steigeisen" => 12 }
    def demand
      @demand ||= Hash.new(0).tap do |totals|
        assignments.each do |assignment|
          assignment.helper_position.needs.each do |name, count|
            next if own_crampons?(assignment, name)

            key = InventoryItem.key(name)
            totals[key] += count
            names[key] ||= name
          end
        end
      end
    end

    def names = @names ||= {}

    def own_crampons?(assignment, name) = InventoryItem.key(name).start_with?("steigeisen") && assignment.helper_contact&.own_crampons == "yes"

    def size_rows(group, key)
      stock = group.each_with_object(Hash.new(0)) { |item, totals| totals[InventoryItem.key(item.size)] += item.quantity }
      labels = group.to_h { |item| [ InventoryItem.key(item.size), item.size ] }
      need = Hash.new(0)
      assignments.each do |assignment|
        next unless assignment.helper_position.needs.keys.any? { |name| InventoryItem.key(name) == key } && !own_crampons?(assignment, group.first.name)

        contact = assignment.helper_contact
        size = InventoryItem.key(contact&.crampon_size)
        bucket = if contact.nil? then :open elsif size.blank? then :unknown else size end
        labels[bucket] ||= contact&.crampon_size
        need[bucket] += 1
      end
      sized = (stock.keys | need.keys.grep(String)).sort_by { |size| [ size.to_f, size ] }
      rows = sized.map { |size| SizeRow.new(label: labels[size].presence || "–", stock: stock[size], need: need[size], kind: :size) }
      rows << SizeRow.new(label: nil, stock: nil, need: need[:unknown], kind: :unknown) if need[:unknown].positive?
      rows << SizeRow.new(label: nil, stock: nil, need: need[:open], kind: :open) if need[:open].positive?
      rows
    end
end
