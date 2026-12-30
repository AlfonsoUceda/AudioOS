# A stored binary with its technical metadata and provenance. Never overwritten.
class Asset < ApplicationRecord
  include Immutable

  KINDS = %w[generated_speech voice_preview uploaded_audio processed_speech render].freeze

  belongs_to :workspace
  belongs_to :blob, class_name: "ActiveStorage::Blob"

  validates :kind, inclusion: { in: KINDS }
end
