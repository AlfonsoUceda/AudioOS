module AgentTools
  class RestoreRevision < Base
    def description = "Bring the project back to an earlier revision, as a new revision."
    def parameters = { number: { type: "integer", description: "Revision number" } }
    def summary(_run, args) = "Restore revision #{args[:number]}"
    def call(run, args) = Revisions::Restore.call(revision: run.revision(args[:number]), author: run.author)
  end
end
