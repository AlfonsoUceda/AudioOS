module Segments
  # Replaces a segment's effects. Its takes are untouched, so any change can be undone.
  class SetEffects
    def self.call(segment:, author:, effects:)
      effects = Effects::Normalize.call(effects)
      Revisions::Commit.call(project: segment.project, author:, operation: "segment.effects_changed",
                             details: { segment_id: segment.id }) do
        Segment.kept.find(segment.id).tap do |current|
          current.update!(effects:)
          Effects::Prepare.call(current)
        end
      end
    end
  end
end
