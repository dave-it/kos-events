# Zwei Kontakte mit gleichem Namen, die verschiedene Personen sind.
class ContactDistinctPair < ApplicationRecord
  def self.mark!(a, b)
    first, second = [ a.id, b.id ].sort
    find_or_create_by!(first_id: first, second_id: second)
  end
end
