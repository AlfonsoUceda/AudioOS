# Tracks and segments are discarded, never deleted, so that older revisions can be restored.
module Discardable
  extend ActiveSupport::Concern

  included { scope :kept, -> { where(discarded_at: nil) } }

  def discarded? = discarded_at.present?
end
