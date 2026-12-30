# A project revision turned into one finished file, which can be a ZIP of several. The revision never changes, so asking again
# with the same settings returns the same render.
class Render < ApplicationRecord
  include BackgroundWork

  JOB = "Renders::ExecuteJob"

  belongs_to :project
  belongs_to :project_revision
  belongs_to :requested_by, class_name: "User"

  # segment_times maps each spoken segment to its start and end in the mix, in milliseconds. It is null
  # until the render succeeds, and for renders made before there were subtitles.

  attr_readonly :workspace_id, :project_id, :project_revision_id, :requested_by_id, :settings, :fingerprint

  def announce = Webhooks::Publish.render(self)

  def self.fingerprint(settings)
    Digest::SHA256.hexdigest(
      [ AudioProcessing::Mixdown::VERSION, AudioProcessing::Effects::VERSION, settings.sort ].to_json
    )
  end
end
