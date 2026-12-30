class Project < ApplicationRecord
  belongs_to :workspace
  has_many :all_tracks, class_name: "Track"
  has_many :tracks, -> { kept.order(:position, :id) }
  has_many :revisions, class_name: "ProjectRevision"

  normalizes :name, with: NORMALIZE_NAME
  normalizes :description, with: NORMALIZE_TEXT
  validates :name, presence: true, length: { maximum: 200 }
  validates :description, length: { maximum: 5_000 }
end
