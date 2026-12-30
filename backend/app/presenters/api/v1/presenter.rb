module Api
  module V1
    # The public JSON shape of each resource. Changing a field here changes the API contract.
    module Presenter
      module_function

      def workspace(record) = record.slice(:id, :name, :created_at)

      def speaker(record)
        record.slice(:id, :workspace_id, :name, :description, :created_at)
              .merge(voices: record.voices.map { _1.slice(:provider, :voice_id) })
      end

      def project(record)
        record.slice(:id, :workspace_id, :name, :description, :created_at, :updated_at)
              .merge(revision: record.head_revision_number)
      end

      def project_with_content(record)
        tracks = record.tracks.preload(segments: :current_generation)
        latest = Generation.latest_by_segment(tracks.flat_map { |item| item.segments.map(&:id) })
        project(record).merge(tracks: tracks.map { |item|
          track(item).merge(segments: item.segments.map { segment(_1, latest_generation: latest[_1.id]) })
        })
      end

      def track(record) = record.slice(:id, :project_id, :name, :position)

      # latest_generation is the most recent attempt, which may be running, failed or not in use.
      def segment(record, latest_generation: Generation.latest_by_segment([ record.id ])[record.id])
        record.slice(:id, :track_id, :position, :text, :speaker_id, :audio_status, :current_generation_id)
              .merge(asset_id: record.current_generation&.asset_id,
                     latest_generation: latest_generation && attempt(latest_generation))
      end

      def generation(record)
        record.slice(:id, :segment_id, :speaker_id, :status, :text, :provider, :model, :model_version, :voice_id,
                     :options, :attempts, :asset_id, :cost_micros, :cost_currency, :provider_latency_ms,
                     :created_at, :started_at, :finished_at)
              .merge(error: error(record))
      end

      def attempt(record) = record.slice(:id, :status).merge(error: error(record))

      def error(record)
        { code: record.error_code, message: record.error_message } if record.error_code
      end

      def asset(record)
        record.slice(:id, :workspace_id, :kind, :mime_type, :codec, :duration_ms, :sample_rate, :channels, :byte_size,
                     :sha256, :provenance, :licensing, :created_at)
              .merge(download_path: "/api/v1/assets/#{record.id}/download")
      end

      def revision(record) = record.slice(:id, :project_id, :number, :operation, :details, :author_id, :created_at)
      def revision_with_snapshot(record) = revision(record).merge(snapshot: record.snapshot)

      # changes is a preview while the plan waits, and what really changed once it is applied.
      def agent_session(record)
        record.slice(:id, :project_id, :requested_by_id, :instruction, :focus_segment_id, :status, :planner,
                     :planner_version, :base_revision_number, :reply, :steps, :estimate, :decided_by_id, :decided_at,
                     :result_revision_number, :generation_ids, :created_at)
              .merge(changes: record.changes_preview, error: error(record))
      end

      def provider(name, adapter)
        {
          name:,
          models: adapter.models.map { |model|
            { id: model.id, operations: model.operations, max_characters: model.max_characters,
              options: model.options.transform_values { |rule|
                { default: rule[:default], min: rule[:range].min, max: rule[:range].max }
              } }
          },
          voices: adapter.voices.map(&:to_h)
        }
      end
    end
  end
end
