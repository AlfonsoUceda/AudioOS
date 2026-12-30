# The semantic unit of production: a piece of text spoken by a speaker.
class Segment < ApplicationRecord
  include Discardable

  belongs_to :track
  belongs_to :speaker, optional: true
  belongs_to :current_generation, class_name: "Generation", optional: true
  has_one :project, through: :track
  has_many :generations

  normalizes :text, with: NORMALIZE_TEXT
  validates :text, presence: true, length: { maximum: 10_000 }
  validates :position, numericality: { only_integer: true, greater_than: 0 }

  # missing: nothing generated yet. stale: text or speaker changed since the audio was made.
  def audio_status
    return "missing" unless current_generation

    current_generation.made_from?(self) ? "current" : "stale"
  end

  # Whether what the listener hears differs from the generated audio.
  def processed? = heard_effects.any? && current_generation.present?

  # Everything that shapes how the segment sounds, in order.
  def heard_effects = effects + track.effects
end
