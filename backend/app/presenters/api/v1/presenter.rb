module Api
  module V1
    # The public JSON shape of each resource. Changing a field here changes the API contract.
    module Presenter
      module_function

      # membership is the current user's: what they may do here.
      def workspace(record, membership:)
        record.slice(:id, :name, :monthly_limit_micros, :created_at).merge(can_edit: membership.can_edit?, can_manage: membership.can_manage?)
      end

      def membership(record)
        record.slice(:id, :workspace_id, :user_id, :role, :created_at).merge(name: record.user.name, email: record.user.email)
      end

      def invitation(record) = record.slice(:id, :workspace_id, :email, :role, :expires_at, :created_at)

      def api_key(record) = record.slice(:id, :workspace_id, :name, :role, :expires_at, :last_used_at, :created_at)

      def webhook(record)
        record.slice(:id, :workspace_id, :url, :events, :disabled_reason, :created_at).merge(enabled: record.enabled?)
      end

      def webhook_delivery(record)
        record.slice(:id, :event, :payload, :status, :attempts, :next_attempt_at, :response_status, :error, :created_at, :finished_at)
              .merge(webhook_id: record.webhook_endpoint_id)
      end

      # What someone with the link sees before joining.
      def invitation_offer(record)
        record.slice(:email, :role, :expires_at)
              .merge(workspace_name: record.workspace.name, invited_by: record.invited_by.name, has_account: record.invitee.present?)
      end

      def speaker(record)
        record.slice(:id, :workspace_id, :name, :description, :created_at)
              .merge(voices: record.voices.map { _1.slice(:provider, :voice_id) })
      end

      def pronunciation(record) = record.slice(:id, :workspace_id, :written, :spoken, :created_at, :updated_at)

      def voice_preview(record)
        record.slice(:id, :workspace_id, :status, :provider, :voice_id, :text, :asset_id, :created_at).merge(error: error(record))
      end

      def project(record, can_edit:)
        record.slice(:id, :workspace_id, :name, :description, :created_at, :updated_at)
              .merge(revision: record.head_revision_number, can_edit:)
      end

      def project_with_content(record, can_edit:)
        tracks = record.tracks.preload(segments: [ :uploaded_asset, { current_generation: :asset } ])
        segments = tracks.flat_map(&:segments)
        latest = Generation.latest_by_segment(segments.map(&:id))
        processed = ProcessedTake.by_segment(segments)
        project(record, can_edit:).merge(tracks: tracks.map { |item|
          track(item).merge(segments: item.segments.map { segment(_1, latest_generation: latest[_1.id], processed_take: processed[_1.id]) })
        })
      end

      def track(record) = record.slice(:id, :project_id, :name, :position, :duck_db, :effects)

      # latest_generation is the most recent attempt, which may be running, failed or not in use.
      def segment(record, latest_generation: Generation.latest_by_segment([ record.id ])[record.id],
                  processed_take: ProcessedTake.by_segment([ record ])[record.id])
        record.slice(:id, :track_id, :position, :kind, :text, :speaker_id, :pause_before_ms, :audio_status, :current_generation_id,
                     :effects)
              .merge(asset_id: record.source_asset_id, playback: playback(record, processed_take),
                     latest_generation: latest_generation && attempt(latest_generation))
      end

      # What a listener should hear: the segment's audio in use, after its effects and its track's.
      def playback(segment, processed_take)
        return ready_playback(segment.source_asset) unless segment.processed?
        return ready_playback(processed_take.asset) if processed_take&.succeeded?

        { status: processed_take&.failed? ? "failed" : "processing", asset_id: nil, duration_ms: nil,
          error: processed_take && error(processed_take) }
      end

      def ready_playback(asset)
        { status: asset ? "ready" : "missing", asset_id: asset&.id, duration_ms: asset&.duration_ms, error: nil }
      end

      def generation(record)
        record.slice(:id, :segment_id, :speaker_id, :status, :text, :spoken_text, :provider, :model, :model_version, :voice_id,
                     :options, :attempts, :asset_id, :cost_micros, :cost_currency, :provider_latency_ms,
                     :created_at, :started_at, :finished_at)
              .merge(error: error(record))
      end

      def attempt(record) = record.slice(:id, :status).merge(error: error(record))

      def error(record)
        { code: record.error_code, message: record.error_message } if record.error_code
      end

      def render(record)
        record.slice(:id, :project_id, :status, :settings, :asset_id, :created_at, :started_at, :finished_at)
              .merge(revision: record.project_revision.number, has_subtitles: record.segment_times.present?, error: error(record))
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

      def workflow(record)
        record.slice(:id, :workspace_id, :name, :description, :steps, :version, :created_by_id, :created_at, :updated_at)
      end

      # failed_steps counts failures, including those the workflow was told to continue after.
      def workflow_run(record)
        steps = record.steps.to_a
        pending = record.approvals.find(&:pending?) if record.awaiting_approval?
        record.slice(:id, :project_id, :workflow_id, :workflow_version, :status, :requested_by_id, :cancelled_by_id,
                     :created_at, :finished_at)
              .merge(workflow_name: record.workflow.name, failed_steps: steps.count(&:failed?),
                     approval: pending && approval(pending), steps: steps.map { workflow_step_run(_1) })
      end

      def workflow_step_run(record)
        record.slice(:position, :operation, :params, :condition, :on_failure, :retries, :status, :attempts, :output,
                     :started_at, :finished_at).merge(error: error(record))
      end

      def approval(record)
        record.slice(:id, :project_id, :kind, :message, :estimate, :revision_number, :status, :decided_by_id, :decided_at,
                     :note, :created_at)
              .merge(workflow_run_id: record.workflow_step_run.workflow_run_id, segment_ids: record.scope.keys)
      end

      def workflow_operation(operation)
        { name: operation.name, description: operation.description, needs_approval: operation.needs_approval?,
          repeatable: operation.repeatable? }
      end

      def effect(definition)
        { type: definition.type, targets: definition.targets, params: definition.parameters.transform_values { |rule|
          { default: rule.default, min: rule.range.min, max: rule.range.max, step: rule.step, unit: rule.unit }
        } }
      end

      def provider(name, adapter)
        {
          name:,
          models: adapter.models.map { |model|
            { id: model.id, operations: model.operations, max_characters: model.max_characters,
              max_bytes: model.max_bytes,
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
