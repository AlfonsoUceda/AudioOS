module AgentTools
  class CompareRevisions < Base
    def description = "Show what changed between two revisions."

    def parameters
      { from: { type: "integer", description: "Earlier revision number" },
        to: { type: "integer", description: "Later revision number" } }
    end

    def read_only? = true
    def summary(_run, args) = "Compare revision #{args[:from]} with revision #{args[:to]}"
    def call(run, args) = Revisions::Compare.call(from: run.revision(args[:from]), to: run.revision(args[:to]))
  end
end
