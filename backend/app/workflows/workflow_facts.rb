# What a step's condition can ask about a project.
module WorkflowFacts
  ALL = {
    "segments" => "Segments in the project",
    "segments_to_generate" => "Segments without audio, or whose text or speaker changed since",
    "characters_to_generate" => "Characters of text in those segments"
  }.freeze
end
