# One attempt to produce audio for a segment with a given provider, model and parameters.
class Generation < ApplicationRecord
  STATUSES = %w[queued processing succeeded failed].freeze

  belongs_to :workspace
  belongs_to :segment
  belongs_to :speaker
  belongs_to :requested_by, class_name: "User"
  belongs_to :asset, optional: true

  attr_readonly :workspace_id, :segment_id, :speaker_id, :requested_by_id, :text, :spoken_text, :provider, :model,
                :voice_id, :options, :idempotency_key, :request_fingerprint

  validates :status, inclusion: { in: STATUSES }
  STATUSES.each { |name| define_method(:"#{name}?") { status == name } }

  # What the provider is asked to say: the text after the workspace's pronunciations.
  def said = spoken_text || text

  def running? = queued? || processing?

  # { segment_id => most recent generation }
  def self.latest_by_segment(segment_ids)
    where(segment_id: segment_ids).select("DISTINCT ON (segment_id) generations.*")
      .order(:segment_id, created_at: :desc, id: :desc).index_by(&:segment_id)
  end

  def made_from?(segment) = text == segment.text && speaker_id == segment.speaker_id
end
