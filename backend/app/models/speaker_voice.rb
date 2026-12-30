class SpeakerVoice < ApplicationRecord
  belongs_to :speaker

  validates :voice_id, presence: true
  validates :provider, presence: true, uniqueness: { scope: :speaker_id }
end
