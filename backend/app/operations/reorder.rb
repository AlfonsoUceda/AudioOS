# Puts a record at a 1-based position among its siblings and renumbers them without gaps.
# Call it while holding the project lock.
class Reorder
  def self.call(record:, siblings:, position:)
    ordered = siblings.where.not(id: record.id).order(:position, :id).to_a
    ordered.insert((position - 1).clamp(0, ordered.size), record)
    ordered.each.with_index(1) { |item, number| item.update!(position: number) }
  end
end
