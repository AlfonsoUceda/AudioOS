module WorkflowOperations
  # The optional `only` parameter: which segments a step works on. A track is given by name,
  # because the same workflow runs on many projects.
  module Selection
    private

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
