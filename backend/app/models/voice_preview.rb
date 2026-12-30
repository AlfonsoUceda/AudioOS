# A short text said by a provider's voice, to hear the voice before choosing it. A workspace pays
# once for each text and voice: asking again returns the same preview.
class VoicePreview < ApplicationRecord
  include BackgroundWork

  JOB = "VoicePreviews::ExecuteJob"
  STALLED_AFTER = 15.minutes

  belongs_to :requested_by, class_name: "User"

  attr_readonly :workspace_id, :requested_by_id, :provider, :model, :voice_id, :text

  # Not repeated, unlike other background work, because the provider may already have charged for it.
  def self.recover_stalled
    where(status: "processing", started_at: ...STALLED_AFTER.ago).find_each do |preview|
      preview.fail_with("stalled", "The worker stopped before finishing.")
    end
  end
end
