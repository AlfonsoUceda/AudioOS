class Track < ApplicationRecord
  include Discardable

  belongs_to :project
  has_many :all_segments, class_name: "Segment"
  has_many :segments, -> { kept.order(:position, :id) }, inverse_of: :track

  normalizes :name, with: NORMALIZE_NAME
  validates :name, presence: true, length: { maximum: 200 }
  validates :position, numericality: { only_integer: true, greater_than: 0 }
  # How many decibels the track is lowered while tracks that are not lowered themselves sound.
  validates :duck_db, numericality: { only_integer: true, in: 0..40 }
end
