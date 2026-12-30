# A project revision turned into one finished file. The revision never changes, so asking again
# with the same settings returns the same render.
class Render < ApplicationRecord
  include BackgroundWork

  JOB = "Renders::ExecuteJob"

  belongs_to :project
  belongs_to :project_revision
  belongs_to :requested_by, class_name: "User"

  attr_readonly :workspace_id, :project_id, :project_revision_id, :requested_by_id, :settings, :fingerprint

  def announce = Webhooks::Publish.render(self)

  def self.fingerprint(settings)
    Digest::SHA256.hexdigest(
      [ AudioProcessing::Mixdown::VERSION, AudioProcessing::Effects::VERSION, settings.sort ].to_json
    )
  end
end
