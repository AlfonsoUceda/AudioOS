module Assets
  # Deletes audio that nothing uses and that can be made again: processed takes and old exports.
  # Generated speech is never a candidate, because making it again costs money and sounds different.
  # Neither are uploads, because AudioOS cannot make them again.
  # Off unless AUDIO_CLEANUP is "on". The preview always works and changes nothing.
  class Cleanup
    PROCESSED_AFTER = 30.days
    EXPORTS_AFTER = 90.days

    Item = Data.define(:kind, :id, :filename, :byte_size, :last_requested_at)

    def self.enabled? = ENV["AUDIO_CLEANUP"] == "on"

    # What a run would delete now.
    def self.preview = SOURCES.flat_map { |source| source.unused(source.old.preload(asset: :blob).to_a).map { item(_1) } }

    # Returns the deleted items.
    def self.call
      raise DomainError.new("cleanup_disabled", "The cleanup is switched off.") unless enabled?

      SOURCES.flat_map { |source| source.old.find_each.filter_map { |record| delete(source, record) } }
    end

    # Checks again under a lock, because the record may have come back into use.
    def self.delete(source, record)
      blob = item = nil
      record.class.transaction do
        record = source.old.lock.find_by(id: record.id)
        next if record.nil? || source.unused([ record ]).empty?

        item = item(record)
        blob = record.asset&.blob
        record.delete
        Asset.where(id: record.asset_id).delete_all # Assets are read-only to everything else.
        blob&.destroy!
      end
      return unless item

      Rails.event.notify("audioos.cleanup.deleted", **item.to_h)
      blob&.delete # The file itself, only once the records are gone for good.
      item
    end

    def self.item(record)
      blob = record.asset&.blob
      Item.new(kind: record.model_name.singular, id: record.id, filename: blob&.filename.to_s, byte_size: blob&.byte_size.to_i,
               last_requested_at: record.updated_at)
    end
    private_class_method :delete, :item

    module ProcessedTakes
      def self.old = ProcessedTake.where(status: %w[succeeded failed], updated_at: ...PROCESSED_AFTER.ago)

      # Restoring a revision or a removed segment makes the audio again, so only live segments count.
      def self.unused(takes)
        segments = Segment.kept.left_joins(:current_generation)
                          .where("COALESCE(segments.uploaded_asset_id, generations.asset_id) IN (?)", takes.map(&:source_asset_id))
                          .preload(:track, :current_generation)
        takes - ProcessedTake.by_segment(segments).values
      end
    end

    module Exports
      def self.old = Render.where(status: %w[succeeded failed], updated_at: ...EXPORTS_AFTER.ago)

      # Keeps each project's latest export, and those that a workflow run offers for download.
      def self.unused(renders)
        latest = Render.where(project_id: renders.map(&:project_id), status: "succeeded")
                       .select("DISTINCT ON (project_id) id").order(:project_id, created_at: :desc, id: :desc).map(&:id)
        delivered = WorkflowStepRun.where("output->>'render_id' IN (?)", renders.map(&:id)).pluck(Arel.sql("output->>'render_id'"))
        renders.reject { _1.id.in?(latest + delivered) }
      end
    end

    SOURCES = [ ProcessedTakes, Exports ].freeze
  end
end
