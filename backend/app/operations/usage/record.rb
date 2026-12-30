module Usage
  # Records a provider call as soon as it returns. The audio may still be rejected or arrive too
  # late to be used, but the provider charges for it all the same.
  class Record
    def self.call(generation:, speech:)
      UsageRecord.create!(
        workspace_id: generation.workspace_id, project_id: generation.segment.track.project_id, generation:,
        attempt: generation.attempts, provider: generation.provider, model: generation.model,
        characters: generation.text.length, cost_micros: speech.cost_micros, cost_currency: speech.cost_currency
      )
    end
  end
end
