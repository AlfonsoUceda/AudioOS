class Track < ApplicationRecord
  include Discardable

  belongs_to :project
  has_many :all_segments, class_name: "Segment"
  has_many :segments, -> { kept.order(:position, :id) }, inverse_of: :track

  normalizes :name, with: NORMALIZE_NAME
  validates :name, presence: true, length: { maximum: 200 }
  validates :position, numericality: { only_integer: true, greater_than: 0 }
end
