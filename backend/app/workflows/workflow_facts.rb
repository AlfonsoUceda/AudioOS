# What a step's condition can ask about a project.
module WorkflowFacts
  ALL = {
    "segments" => "Segments in the project",
    "segments_to_generate" => "Segments without audio, or whose text or speaker changed since",
    "characters_to_generate" => "Characters of text in those segments"
  }.freeze

  def self.met?(condition, project)
    return true if condition.nil?

    fact = of(project).fetch(condition["fact"])
    condition["is"] == "more_than" ? fact > condition["value"] : fact <= condition["value"]
  end

  def self.of(project)
    segments = project.tracks.preload(segments: :current_generation).flat_map(&:segments)
    outdated = segments.reject { _1.audio_status == "current" }
    { "segments" => segments.size, "segments_to_generate" => outdated.size,
      "characters_to_generate" => outdated.sum { _1.text.length } }
  end
end
