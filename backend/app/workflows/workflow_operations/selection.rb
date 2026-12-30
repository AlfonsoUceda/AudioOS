module WorkflowOperations
  # The optional `only` parameter: which segments a step works on. A track is given by name,
  # because the same workflow runs on many projects.
  module Selection
    private

    # In the order the studio shows them. Matching nothing is refused, because a misspelled track
    # would otherwise look like success.
    def selected_segments(step)
      only = step.params["only"]
      tracks = step.workflow_run.project.tracks.preload(segments: [ :current_generation, { speaker: :voices } ]).to_a
      tracks.select! { _1.name.casecmp?(only["track"]) } if only.key?("track")
      segments = tracks.flat_map(&:segments)
      segments.select! { _1.speaker_id == only["speaker_id"] } if only.key?("speaker_id")
      raise DomainError.new("no_matching_segments", "The project has no segments for this step.") if segments.empty?

      segments
    end

    def normalize_selection(only, workspace)
      return {} if only.nil?
      unless only.is_a?(Hash) && (only.keys - %w[track speaker_id]).empty? && only.values.all? { _1.is_a?(String) && _1.present? }
        refuse("'only' accepts a track name and a speaker_id.")
      end
      if only.key?("speaker_id") && !workspace.speakers.exists?(id: only["speaker_id"])
        refuse("The speaker does not exist in this workspace.")
      end

      only.key?("track") ? only.merge("track" => only["track"].delete("\u0000").strip) : only
    end
  end
end
