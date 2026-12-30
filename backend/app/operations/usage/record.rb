module Usage
  # Records a paid call as soon as it returns. The result may still be rejected or arrive too late
  # to be used, but the provider charges for it all the same.
  module Record
    def self.speech(generation:, speech:)
      UsageRecord.create!(
        workspace_id: generation.workspace_id, project_id: generation.segment.track.project_id, generation:,
        attempt: generation.attempts, provider: generation.provider, model: generation.model,
        characters: generation.said.length, cost_micros: speech.cost_micros, cost_currency: speech.cost_currency
      )
    end

    def self.preview(preview:, speech:)
      UsageRecord.create!(
        workspace_id: preview.workspace_id, voice_preview: preview, attempt: preview.attempts, provider: preview.provider,
        model: preview.model, characters: preview.text.length, cost_micros: speech.cost_micros, cost_currency: speech.cost_currency
      )
    end

    # cost_micros: millionths of a US dollar, or nil when unknown.
    def self.plan(session:, planner:, cost_micros:)
      UsageRecord.create!(
        workspace_id: session.project.workspace_id, project_id: session.project_id, agent_session: session,
        provider: planner.name, model: planner.version, cost_micros:, cost_currency: (Limit::CURRENCY if cost_micros)
      )
    end
  end
end
