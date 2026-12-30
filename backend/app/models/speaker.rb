# A logical voice identity. How each provider voices it lives in SpeakerVoice.
class Speaker < ApplicationRecord
  belongs_to :workspace
  has_many :voices, class_name: "SpeakerVoice"

  normalizes :name, with: NORMALIZE_NAME
  normalizes :description, with: NORMALIZE_TEXT
  validates :name, presence: true, length: { maximum: 200 }, uniqueness: { scope: :workspace_id }
  validates :description, length: { maximum: 5_000 }

  def voice_id_for(provider) = voices.find_by(provider:)&.voice_id
end
