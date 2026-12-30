# One attempt to produce audio for a segment with a given provider, model and parameters.
class Generation < ApplicationRecord
  STATUSES = %w[queued processing succeeded failed].freeze

  belongs_to :workspace
  belongs_to :segment
  belongs_to :speaker
  belongs_to :requested_by, class_name: "User"
  belongs_to :asset, optional: true

  attr_readonly :workspace_id, :segment_id, :speaker_id, :requested_by_id, :text, :provider, :model,
                :voice_id, :options, :idempotency_key, :request_fingerprint

  validates :status, inclusion: { in: STATUSES }
  STATUSES.each { |name| define_method(:"#{name}?") { status == name } }

  def made_from?(segment) = text == segment.text && speaker_id == segment.speaker_id
end
