# The semantic unit of production: a piece of text spoken by a speaker, or an uploaded recording,
# piece of music or sound. The text of an upload is only its name.
class Segment < ApplicationRecord
  include Discardable

  belongs_to :track
  belongs_to :speaker, optional: true
  belongs_to :current_generation, class_name: "Generation", optional: true
  belongs_to :uploaded_asset, class_name: "Asset", optional: true
  has_one :project, through: :track
  has_many :generations

  normalizes :text, with: NORMALIZE_TEXT
  validates :text, presence: true, length: { maximum: 10_000 }
  validates :position, numericality: { only_integer: true, greater_than: 0 }
  # The silence before it. Null is the usual gap, or none for the first segment of a track.
  validates :pause_before_ms, numericality: { only_integer: true, in: 0..1.hour.in_milliseconds }, allow_nil: true

  def uploaded? = uploaded_asset_id.present?
  def kind = uploaded? ? "audio" : "speech"

  # The audio before any effects, or nil.
  def source_asset = uploaded? ? uploaded_asset : current_generation&.asset
  def source_asset_id = uploaded_asset_id || current_generation&.asset_id

  # missing: nothing generated yet. stale: text or speaker changed since the audio was made.
  # An upload is always current, because it is not made from anything.
  def audio_status
    return "current" if uploaded?
    return "missing" unless current_generation

    current_generation.made_from?(self) ? "current" : "stale"
  end

  # Whether what the listener hears differs from the source audio.
  def processed? = heard_effects.any? && source_asset_id.present?

  # Everything that shapes how the segment sounds, in order.
  def heard_effects = effects + track.effects

  def require_speech!
    raise DomainError.new("not_speech", "This segment is uploaded audio. It has no speaker or generated speech.") if uploaded?
  end
end
