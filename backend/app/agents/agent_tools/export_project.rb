module AgentTools
  class ExportProject < Base
    def description = "Export the project's latest revision as one audio file. Every segment needs up-to-date audio."
    def parameters = { format: { type: "string", description: "wav, flac or mp3" } }

    # An export needs a finished revision with finished audio, so it cannot follow edits in the same plan.
    def alone? = true
    def summary(_run, args) = "Export the project as #{args[:format].upcase}"
    def call(run, args) = run.export(args[:format])
  end
end
