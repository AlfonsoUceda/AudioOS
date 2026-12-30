module Effects
  # Makes sure the audio a segment plays, its take with its effects, exists or is on its way.
  # Call it inside the change that altered the segment's take, track or effects.
  class Prepare
    def self.call(segment)
      return unless segment.processed?

      source = segment.current_generation.asset
      fingerprint = ProcessedTake.fingerprint(segment.heard_effects)
      take = ProcessedTake.create_or_find_by!(source_asset: source, fingerprint:) do |record|
        record.workspace_id = source.workspace_id
        record.effects = segment.heard_effects
        record.correlation_id = Rails.event.context[:correlation_id]
      end
      take.previously_new_record? ? take.enqueue : take.retry_if_failed
    end
  end
end
