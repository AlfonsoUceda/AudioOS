# This file is auto-generated from the current state of the database. Instead
# of editing this file, please use the migrations feature of Active Record to
# incrementally modify your database, and then regenerate this schema definition.
#
# This file is the source Rails uses to define your schema when running `bin/rails
# db:schema:load`. When creating a new database, `bin/rails db:schema:load` tends to
# be faster and is potentially less error prone than running all of your
# migrations from scratch. Old migrations may fail to apply correctly if those
# migrations use external dependencies or application code.
#
# It's strongly recommended that you check this file into your version control system.

ActiveRecord::Schema[8.1].define(version: 2026_12_30_230000) do
  # These are extensions that must be enabled in order to support this database
  enable_extension "pg_catalog.plpgsql"

  create_table "active_storage_attachments", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.string "name", null: false
    t.string "record_type", null: false
    t.uuid "record_id", null: false
    t.uuid "blob_id", null: false
    t.datetime "created_at", null: false
    t.index ["blob_id"], name: "index_active_storage_attachments_on_blob_id"
    t.index ["record_type", "record_id", "name", "blob_id"], name: "index_active_storage_attachments_uniqueness", unique: true
  end

  create_table "active_storage_blobs", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.string "key", null: false
    t.string "filename", null: false
    t.string "content_type"
    t.text "metadata"
    t.string "service_name", null: false
    t.bigint "byte_size", null: false
    t.string "checksum"
    t.datetime "created_at", null: false
    t.index ["key"], name: "index_active_storage_blobs_on_key", unique: true
  end

  create_table "active_storage_variant_records", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.uuid "blob_id", null: false
    t.string "variation_digest", null: false
    t.index ["blob_id", "variation_digest"], name: "index_active_storage_variant_records_uniqueness", unique: true
  end

  create_table "agent_sessions", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.uuid "project_id", null: false
    t.uuid "requested_by_id", null: false
    t.uuid "focus_segment_id"
    t.text "instruction", null: false
    t.string "correlation_id"
    t.string "status", default: "planning", null: false
    t.string "planner", null: false
    t.string "planner_version", null: false
    t.integer "base_revision_number"
    t.text "reply"
    t.jsonb "steps", default: [], null: false
    t.jsonb "estimate", default: {}, null: false
    t.jsonb "changes_preview"
    t.uuid "decided_by_id"
    t.datetime "decided_at"
    t.integer "result_revision_number"
    t.uuid "generation_ids", default: [], null: false, array: true
    t.string "error_code"
    t.text "error_message"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.bigint "max_cost_micros"
    t.index ["decided_by_id"], name: "index_agent_sessions_on_decided_by_id"
    t.index ["focus_segment_id"], name: "index_agent_sessions_on_focus_segment_id"
    t.index ["project_id", "created_at"], name: "index_agent_sessions_on_project_id_and_created_at"
    t.index ["requested_by_id"], name: "index_agent_sessions_on_requested_by_id"
    t.index ["status", "created_at"], name: "index_agent_sessions_on_status_and_created_at"
    t.check_constraint "(status::text = ANY (ARRAY['applied'::character varying::text, 'rejected'::character varying::text])) = (decided_by_id IS NOT NULL)", name: "agent_sessions_decided_by_someone"
    t.check_constraint "status::text = ANY (ARRAY['planning'::character varying::text, 'answered'::character varying::text, 'awaiting_approval'::character varying::text, 'applied'::character varying::text, 'rejected'::character varying::text, 'outdated'::character varying::text, 'failed'::character varying::text])", name: "agent_sessions_status_check"
  end

  create_table "api_tokens", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.uuid "user_id", null: false
    t.string "name", null: false
    t.string "token_digest", null: false
    t.datetime "expires_at"
    t.datetime "revoked_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.uuid "workspace_id"
    t.string "role"
    t.datetime "last_used_at"
    t.index ["token_digest"], name: "index_api_tokens_on_token_digest", unique: true
    t.index ["user_id"], name: "index_api_tokens_on_user_id"
    t.index ["workspace_id"], name: "index_api_tokens_on_workspace_id"
    t.check_constraint "(workspace_id IS NULL) = (role IS NULL)", name: "api_tokens_key_has_role"
    t.check_constraint "role::text = ANY (ARRAY['editor'::character varying::text, 'viewer'::character varying::text])", name: "api_tokens_role_check"
  end

  create_table "approvals", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.uuid "workspace_id", null: false
    t.uuid "project_id", null: false
    t.uuid "workflow_step_run_id", null: false
    t.string "kind", null: false
    t.text "message", null: false
    t.jsonb "estimate", default: {}, null: false
    t.jsonb "scope", default: {}, null: false
    t.integer "revision_number", null: false
    t.string "status", default: "pending", null: false
    t.uuid "decided_by_id"
    t.datetime "decided_at"
    t.text "note"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["decided_by_id"], name: "index_approvals_on_decided_by_id"
    t.index ["project_id"], name: "index_approvals_on_project_id"
    t.index ["workflow_step_run_id"], name: "index_approvals_on_workflow_step_run_id"
    t.index ["workflow_step_run_id"], name: "index_approvals_one_pending_per_step", unique: true, where: "((status)::text = 'pending'::text)"
    t.index ["workspace_id", "status", "created_at"], name: "index_approvals_on_workspace_id_and_status_and_created_at"
    t.check_constraint "(status::text = ANY (ARRAY['approved'::character varying::text, 'rejected'::character varying::text])) = (decided_by_id IS NOT NULL)", name: "approvals_decided_by_someone"
    t.check_constraint "kind::text = ANY (ARRAY['review'::character varying::text, 'cost'::character varying::text])", name: "approvals_kind_check"
    t.check_constraint "status::text = ANY (ARRAY['pending'::character varying::text, 'approved'::character varying::text, 'rejected'::character varying::text, 'outdated'::character varying::text, 'cancelled'::character varying::text])", name: "approvals_status_check"
  end

  create_table "assets", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.uuid "workspace_id", null: false
    t.uuid "blob_id", null: false
    t.string "kind", null: false
    t.string "mime_type", null: false
    t.string "codec", null: false
    t.integer "duration_ms", null: false
    t.integer "sample_rate", null: false
    t.integer "channels", null: false
    t.bigint "byte_size", null: false
    t.string "sha256", null: false
    t.jsonb "provenance", default: {}, null: false
    t.jsonb "licensing", default: {}, null: false
    t.datetime "created_at", null: false
    t.index ["blob_id"], name: "index_assets_on_blob_id", unique: true
    t.index ["workspace_id"], name: "index_assets_on_workspace_id"
  end

  create_table "generations", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.uuid "workspace_id", null: false
    t.uuid "segment_id", null: false
    t.uuid "speaker_id", null: false
    t.uuid "requested_by_id", null: false
    t.uuid "asset_id"
    t.string "status", default: "queued", null: false
    t.text "text", null: false
    t.string "provider", null: false
    t.string "model", null: false
    t.string "voice_id", null: false
    t.jsonb "options", default: {}, null: false
    t.string "idempotency_key"
    t.string "request_fingerprint", null: false
    t.string "correlation_id"
    t.integer "attempts", default: 0, null: false
    t.datetime "started_at"
    t.datetime "finished_at"
    t.integer "provider_latency_ms"
    t.string "provider_request_id"
    t.string "model_version"
    t.bigint "cost_micros"
    t.string "cost_currency"
    t.string "error_code"
    t.text "error_message"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.bigint "max_cost_micros"
    t.text "spoken_text"
    t.index ["asset_id"], name: "index_generations_on_asset_id", unique: true
    t.index ["requested_by_id"], name: "index_generations_on_requested_by_id"
    t.index ["segment_id", "created_at"], name: "index_generations_on_segment_id_and_created_at"
    t.index ["speaker_id"], name: "index_generations_on_speaker_id"
    t.index ["status", "started_at"], name: "index_generations_on_status_and_started_at"
    t.index ["workspace_id", "idempotency_key"], name: "index_generations_on_workspace_id_and_idempotency_key", unique: true
    t.check_constraint "(status::text = 'succeeded'::text) = (asset_id IS NOT NULL)", name: "generations_asset_when_succeeded"
    t.check_constraint "status::text = ANY (ARRAY['queued'::character varying::text, 'processing'::character varying::text, 'succeeded'::character varying::text, 'failed'::character varying::text])", name: "generations_status_check"
  end

  create_table "invitations", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.uuid "workspace_id", null: false
    t.uuid "invited_by_id", null: false
    t.string "email", null: false
    t.string "role", null: false
    t.string "token_digest", null: false
    t.datetime "expires_at", null: false
    t.datetime "accepted_at"
    t.datetime "revoked_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["invited_by_id"], name: "index_invitations_on_invited_by_id"
    t.index ["token_digest"], name: "index_invitations_on_token_digest", unique: true
    t.index ["workspace_id", "email"], name: "index_invitations_on_open_email", unique: true, where: "((accepted_at IS NULL) AND (revoked_at IS NULL))"
    t.check_constraint "role::text = ANY (ARRAY['editor'::character varying::text, 'viewer'::character varying::text])", name: "invitations_role_check"
  end

  create_table "memberships", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.uuid "workspace_id", null: false
    t.uuid "user_id", null: false
    t.string "role", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["user_id"], name: "index_memberships_on_user_id"
    t.index ["workspace_id", "user_id"], name: "index_memberships_on_workspace_id_and_user_id", unique: true
    t.check_constraint "role::text = ANY (ARRAY['owner'::character varying::text, 'editor'::character varying::text, 'viewer'::character varying::text])", name: "memberships_role_check"
  end

  create_table "processed_takes", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.uuid "workspace_id", null: false
    t.uuid "source_asset_id", null: false
    t.uuid "asset_id"
    t.jsonb "effects", null: false
    t.string "fingerprint", null: false
    t.string "status", default: "queued", null: false
    t.string "correlation_id"
    t.integer "attempts", default: 0, null: false
    t.datetime "started_at"
    t.datetime "finished_at"
    t.string "error_code"
    t.text "error_message"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["asset_id"], name: "index_processed_takes_on_asset_id", unique: true
    t.index ["source_asset_id", "fingerprint"], name: "index_processed_takes_on_source_asset_id_and_fingerprint", unique: true
    t.index ["status", "started_at"], name: "index_processed_takes_on_status_and_started_at"
    t.index ["workspace_id"], name: "index_processed_takes_on_workspace_id"
    t.check_constraint "(status::text = 'succeeded'::text) = (asset_id IS NOT NULL)", name: "processed_takes_asset_when_succeeded"
    t.check_constraint "status::text = ANY (ARRAY['queued'::character varying::text, 'processing'::character varying::text, 'succeeded'::character varying::text, 'failed'::character varying::text])", name: "processed_takes_status_check"
  end

  create_table "project_revisions", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.uuid "project_id", null: false
    t.uuid "author_id", null: false
    t.integer "number", null: false
    t.string "operation", null: false
    t.jsonb "details", default: {}, null: false
    t.jsonb "snapshot", null: false
    t.datetime "created_at", null: false
    t.index ["author_id"], name: "index_project_revisions_on_author_id"
    t.index ["project_id", "number"], name: "index_project_revisions_on_project_id_and_number", unique: true
  end

  create_table "projects", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.uuid "workspace_id", null: false
    t.string "name", null: false
    t.text "description"
    t.integer "head_revision_number", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["workspace_id"], name: "index_projects_on_workspace_id"
  end

  create_table "pronunciations", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.uuid "workspace_id", null: false
    t.string "written", null: false
    t.string "spoken", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["workspace_id", "written"], name: "index_pronunciations_on_workspace_id_and_written", unique: true
  end

  create_table "renders", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.uuid "workspace_id", null: false
    t.uuid "project_id", null: false
    t.uuid "project_revision_id", null: false
    t.uuid "requested_by_id", null: false
    t.uuid "asset_id"
    t.jsonb "settings", null: false
    t.string "fingerprint", null: false
    t.string "status", default: "queued", null: false
    t.string "correlation_id"
    t.integer "attempts", default: 0, null: false
    t.datetime "started_at"
    t.datetime "finished_at"
    t.string "error_code"
    t.text "error_message"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.jsonb "segment_times"
    t.index ["asset_id"], name: "index_renders_on_asset_id", unique: true
    t.index ["project_id", "created_at"], name: "index_renders_on_project_id_and_created_at"
    t.index ["project_revision_id", "fingerprint"], name: "index_renders_on_project_revision_id_and_fingerprint", unique: true
    t.index ["requested_by_id"], name: "index_renders_on_requested_by_id"
    t.index ["status", "started_at"], name: "index_renders_on_status_and_started_at"
    t.index ["workspace_id"], name: "index_renders_on_workspace_id"
    t.check_constraint "(status::text = 'succeeded'::text) = (asset_id IS NOT NULL)", name: "renders_asset_when_succeeded"
    t.check_constraint "status::text = ANY (ARRAY['queued'::character varying::text, 'processing'::character varying::text, 'succeeded'::character varying::text, 'failed'::character varying::text])", name: "renders_status_check"
  end

  create_table "segments", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.uuid "track_id", null: false
    t.uuid "speaker_id"
    t.uuid "current_generation_id"
    t.text "text", null: false
    t.integer "position", null: false
    t.datetime "discarded_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.jsonb "effects", default: [], null: false
    t.uuid "uploaded_asset_id"
    t.integer "pause_before_ms"
    t.index ["current_generation_id"], name: "index_segments_on_current_generation_id"
    t.index ["speaker_id"], name: "index_segments_on_speaker_id"
    t.index ["track_id", "position"], name: "index_segments_on_track_id_and_position"
    t.index ["uploaded_asset_id"], name: "index_segments_on_uploaded_asset_id"
    t.check_constraint "uploaded_asset_id IS NULL OR speaker_id IS NULL AND current_generation_id IS NULL", name: "segments_speech_or_upload"
  end

  create_table "solid_queue_batch_executions", force: :cascade do |t|
    t.bigint "job_id", null: false
    t.bigint "batch_id", null: false
    t.datetime "created_at", null: false
    t.index ["batch_id"], name: "index_solid_queue_batch_executions_on_batch_id"
    t.index ["job_id"], name: "index_solid_queue_batch_executions_on_job_id", unique: true
  end

  create_table "solid_queue_batches", force: :cascade do |t|
    t.string "active_job_batch_id"
    t.string "description"
    t.text "on_finish"
    t.text "on_success"
    t.text "on_failure"
    t.text "metadata"
    t.integer "total_jobs", default: 0, null: false
    t.integer "completed_jobs", default: 0, null: false
    t.integer "failed_jobs", default: 0, null: false
    t.datetime "enqueued_at"
    t.datetime "finished_at"
    t.datetime "failed_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["active_job_batch_id"], name: "index_solid_queue_batches_on_active_job_batch_id", unique: true
    t.index ["finished_at"], name: "index_solid_queue_batches_on_finished_at"
  end

  create_table "solid_queue_blocked_executions", force: :cascade do |t|
    t.bigint "job_id", null: false
    t.string "queue_name", null: false
    t.integer "priority", default: 0, null: false
    t.string "concurrency_key", null: false
    t.datetime "expires_at", null: false
    t.datetime "created_at", null: false
    t.index ["concurrency_key", "priority", "job_id"], name: "index_solid_queue_blocked_executions_for_release"
    t.index ["expires_at", "concurrency_key"], name: "index_solid_queue_blocked_executions_for_maintenance"
    t.index ["job_id"], name: "index_solid_queue_blocked_executions_on_job_id", unique: true
  end

  create_table "solid_queue_claimed_executions", force: :cascade do |t|
    t.bigint "job_id", null: false
    t.bigint "process_id"
    t.datetime "created_at", null: false
    t.index ["job_id"], name: "index_solid_queue_claimed_executions_on_job_id", unique: true
    t.index ["process_id", "job_id"], name: "index_solid_queue_claimed_executions_on_process_id_and_job_id"
  end

  create_table "solid_queue_failed_executions", force: :cascade do |t|
    t.bigint "job_id", null: false
    t.text "error"
    t.datetime "created_at", null: false
    t.index ["job_id"], name: "index_solid_queue_failed_executions_on_job_id", unique: true
  end

  create_table "solid_queue_jobs", force: :cascade do |t|
    t.string "queue_name", null: false
    t.string "class_name", null: false
    t.text "arguments"
    t.integer "priority", default: 0, null: false
    t.string "active_job_id"
    t.datetime "scheduled_at"
    t.datetime "finished_at"
    t.string "concurrency_key"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.bigint "batch_id"
    t.index ["active_job_id"], name: "index_solid_queue_jobs_on_active_job_id"
    t.index ["batch_id"], name: "index_solid_queue_jobs_on_batch_id"
    t.index ["class_name"], name: "index_solid_queue_jobs_on_class_name"
    t.index ["finished_at"], name: "index_solid_queue_jobs_on_finished_at"
    t.index ["queue_name", "finished_at"], name: "index_solid_queue_jobs_for_filtering"
    t.index ["scheduled_at", "finished_at"], name: "index_solid_queue_jobs_for_alerting"
  end

  create_table "solid_queue_pauses", force: :cascade do |t|
    t.string "queue_name", null: false
    t.datetime "created_at", null: false
    t.index ["queue_name"], name: "index_solid_queue_pauses_on_queue_name", unique: true
  end

  create_table "solid_queue_processes", force: :cascade do |t|
    t.string "kind", null: false
    t.datetime "last_heartbeat_at", null: false
    t.bigint "supervisor_id"
    t.integer "pid", null: false
    t.string "hostname"
    t.text "metadata"
    t.datetime "created_at", null: false
    t.string "name", null: false
    t.index ["last_heartbeat_at"], name: "index_solid_queue_processes_on_last_heartbeat_at"
    t.index ["name", "supervisor_id"], name: "index_solid_queue_processes_on_name_and_supervisor_id", unique: true
    t.index ["supervisor_id"], name: "index_solid_queue_processes_on_supervisor_id"
  end

  create_table "solid_queue_ready_executions", force: :cascade do |t|
    t.bigint "job_id", null: false
    t.string "queue_name", null: false
    t.integer "priority", default: 0, null: false
    t.datetime "created_at", null: false
    t.index ["job_id"], name: "index_solid_queue_ready_executions_on_job_id", unique: true
    t.index ["priority", "job_id"], name: "index_solid_queue_poll_all"
    t.index ["queue_name", "priority", "job_id"], name: "index_solid_queue_poll_by_queue"
  end

  create_table "solid_queue_recurring_executions", force: :cascade do |t|
    t.bigint "job_id", null: false
    t.string "task_key", null: false
    t.datetime "run_at", null: false
    t.datetime "created_at", null: false
    t.index ["job_id"], name: "index_solid_queue_recurring_executions_on_job_id", unique: true
    t.index ["task_key", "run_at"], name: "index_solid_queue_recurring_executions_on_task_key_and_run_at", unique: true
  end

  create_table "solid_queue_recurring_tasks", force: :cascade do |t|
    t.string "key", null: false
    t.string "schedule", null: false
    t.string "command", limit: 2048
    t.string "class_name"
    t.text "arguments"
    t.string "queue_name"
    t.integer "priority", default: 0
    t.boolean "static", default: true, null: false
    t.text "description"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["key"], name: "index_solid_queue_recurring_tasks_on_key", unique: true
    t.index ["static"], name: "index_solid_queue_recurring_tasks_on_static"
  end

  create_table "solid_queue_scheduled_executions", force: :cascade do |t|
    t.bigint "job_id", null: false
    t.string "queue_name", null: false
    t.integer "priority", default: 0, null: false
    t.datetime "scheduled_at", null: false
    t.datetime "created_at", null: false
    t.index ["job_id"], name: "index_solid_queue_scheduled_executions_on_job_id", unique: true
    t.index ["scheduled_at", "priority", "job_id"], name: "index_solid_queue_dispatch_all"
  end

  create_table "solid_queue_semaphores", force: :cascade do |t|
    t.string "key", null: false
    t.integer "value", default: 1, null: false
    t.datetime "expires_at", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["expires_at"], name: "index_solid_queue_semaphores_on_expires_at"
    t.index ["key", "value"], name: "index_solid_queue_semaphores_on_key_and_value"
    t.index ["key"], name: "index_solid_queue_semaphores_on_key", unique: true
  end

  create_table "speaker_voices", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.uuid "speaker_id", null: false
    t.string "provider", null: false
    t.string "voice_id", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["speaker_id", "provider"], name: "index_speaker_voices_on_speaker_id_and_provider", unique: true
  end

  create_table "speakers", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.uuid "workspace_id", null: false
    t.string "name", null: false
    t.text "description"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["workspace_id", "name"], name: "index_speakers_on_workspace_id_and_name", unique: true
  end

  create_table "tracks", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.uuid "project_id", null: false
    t.string "name", null: false
    t.integer "position", null: false
    t.datetime "discarded_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.jsonb "effects", default: [], null: false
    t.integer "duck_db", default: 0, null: false
    t.index ["project_id", "position"], name: "index_tracks_on_project_id_and_position"
  end

  create_table "usage_records", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.uuid "workspace_id", null: false
    t.uuid "project_id"
    t.uuid "generation_id"
    t.integer "attempt"
    t.string "provider", null: false
    t.string "model", null: false
    t.integer "characters"
    t.bigint "cost_micros"
    t.string "cost_currency"
    t.datetime "created_at", null: false
    t.uuid "agent_session_id"
    t.uuid "voice_preview_id"
    t.index ["agent_session_id"], name: "index_usage_records_on_agent_session_id"
    t.index ["generation_id", "attempt"], name: "index_usage_records_on_generation_id_and_attempt", unique: true
    t.index ["project_id"], name: "index_usage_records_on_project_id"
    t.index ["voice_preview_id", "attempt"], name: "index_usage_records_on_voice_preview_id_and_attempt", unique: true
    t.index ["workspace_id", "created_at"], name: "index_usage_records_on_workspace_id_and_created_at"
    t.check_constraint "(cost_micros IS NULL) = (cost_currency IS NULL)", name: "usage_records_cost_has_currency"
    t.check_constraint "num_nonnulls(generation_id, agent_session_id, voice_preview_id) = 1 AND (agent_session_id IS NULL) = (attempt IS NOT NULL) AND (agent_session_id IS NULL) = (characters IS NOT NULL) AND (voice_preview_id IS NULL) = (project_id IS NOT NULL)", name: "usage_records_one_source"
  end

  create_table "users", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.string "email", null: false
    t.string "name", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index "lower((email)::text)", name: "index_users_on_lower_email", unique: true
  end

  create_table "voice_previews", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.uuid "workspace_id", null: false
    t.uuid "requested_by_id", null: false
    t.uuid "asset_id"
    t.string "status", default: "queued", null: false
    t.string "provider", null: false
    t.string "model", null: false
    t.string "voice_id", null: false
    t.text "text", null: false
    t.bigint "max_cost_micros"
    t.integer "attempts", default: 0, null: false
    t.datetime "started_at"
    t.datetime "finished_at"
    t.string "error_code"
    t.text "error_message"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["asset_id"], name: "index_voice_previews_on_asset_id", unique: true
    t.index ["requested_by_id"], name: "index_voice_previews_on_requested_by_id"
    t.index ["status", "started_at"], name: "index_voice_previews_on_status_and_started_at"
    t.index ["workspace_id", "provider", "model", "voice_id", "text"], name: "index_voice_previews_on_request", unique: true
    t.check_constraint "(status::text = 'succeeded'::text) = (asset_id IS NOT NULL)", name: "voice_previews_asset_when_succeeded"
  end

  create_table "webhook_deliveries", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.uuid "webhook_endpoint_id", null: false
    t.string "event", null: false
    t.jsonb "payload", null: false
    t.string "status", default: "pending", null: false
    t.integer "attempts", default: 0, null: false
    t.datetime "next_attempt_at"
    t.integer "response_status"
    t.string "error"
    t.datetime "finished_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["status", "next_attempt_at"], name: "index_webhook_deliveries_on_status_and_next_attempt_at"
    t.index ["webhook_endpoint_id", "created_at"], name: "index_webhook_deliveries_on_webhook_endpoint_id_and_created_at"
    t.check_constraint "(status::text = 'pending'::text) = (next_attempt_at IS NOT NULL)", name: "webhook_deliveries_next_attempt_while_pending"
    t.check_constraint "status::text = ANY (ARRAY['pending'::character varying::text, 'succeeded'::character varying::text, 'failed'::character varying::text])", name: "webhook_deliveries_status_check"
  end

  create_table "webhook_endpoints", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.uuid "workspace_id", null: false
    t.uuid "created_by_id", null: false
    t.string "url", null: false
    t.string "events", null: false, array: true
    t.datetime "disabled_at"
    t.string "disabled_reason"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["created_by_id"], name: "index_webhook_endpoints_on_created_by_id"
    t.index ["workspace_id"], name: "index_webhook_endpoints_on_workspace_id"
    t.check_constraint "(disabled_at IS NULL) = (disabled_reason IS NULL)", name: "webhook_endpoints_reason_when_disabled"
  end

  create_table "workflow_runs", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.uuid "workspace_id", null: false
    t.uuid "project_id", null: false
    t.uuid "workflow_id", null: false
    t.integer "workflow_version", null: false
    t.uuid "requested_by_id", null: false
    t.uuid "cancelled_by_id"
    t.string "status", default: "running", null: false
    t.string "correlation_id"
    t.datetime "wake_at"
    t.datetime "finished_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["cancelled_by_id"], name: "index_workflow_runs_on_cancelled_by_id"
    t.index ["project_id", "created_at"], name: "index_workflow_runs_on_project_id_and_created_at"
    t.index ["project_id"], name: "index_workflow_runs_one_active_per_project", unique: true, where: "((status)::text = ANY (ARRAY[('running'::character varying)::text, ('awaiting_approval'::character varying)::text]))"
    t.index ["requested_by_id"], name: "index_workflow_runs_on_requested_by_id"
    t.index ["status", "wake_at"], name: "index_workflow_runs_on_status_and_wake_at"
    t.index ["workflow_id"], name: "index_workflow_runs_on_workflow_id"
    t.index ["workspace_id"], name: "index_workflow_runs_on_workspace_id"
    t.check_constraint "status::text <> 'running'::text OR wake_at IS NOT NULL", name: "workflow_runs_wake_while_running"
    t.check_constraint "status::text = ANY (ARRAY['running'::character varying::text, 'awaiting_approval'::character varying::text, 'succeeded'::character varying::text, 'failed'::character varying::text, 'rejected'::character varying::text, 'cancelled'::character varying::text])", name: "workflow_runs_status_check"
  end

  create_table "workflow_step_runs", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.uuid "workflow_run_id", null: false
    t.integer "position", null: false
    t.string "operation", null: false
    t.jsonb "params", null: false
    t.jsonb "condition"
    t.string "on_failure", null: false
    t.integer "retries", null: false
    t.string "status", default: "pending", null: false
    t.integer "attempts", default: 0, null: false
    t.jsonb "output", default: {}, null: false
    t.string "error_code"
    t.text "error_message"
    t.datetime "started_at"
    t.datetime "finished_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["workflow_run_id", "position"], name: "index_workflow_step_runs_on_workflow_run_id_and_position", unique: true
    t.check_constraint "status::text = ANY (ARRAY['pending'::character varying::text, 'running'::character varying::text, 'awaiting_approval'::character varying::text, 'succeeded'::character varying::text, 'skipped'::character varying::text, 'failed'::character varying::text, 'rejected'::character varying::text, 'cancelled'::character varying::text])", name: "workflow_step_runs_status_check"
  end

  create_table "workflows", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.uuid "workspace_id", null: false
    t.uuid "created_by_id", null: false
    t.string "name", null: false
    t.text "description"
    t.jsonb "steps", null: false
    t.integer "version", default: 1, null: false
    t.datetime "discarded_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["created_by_id"], name: "index_workflows_on_created_by_id"
    t.index ["workspace_id", "created_at"], name: "index_workflows_on_workspace_id_and_created_at"
  end

  create_table "workspaces", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.string "name", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.bigint "monthly_limit_micros"
    t.check_constraint "monthly_limit_micros >= 0", name: "workspaces_limit_not_negative"
  end

  add_foreign_key "active_storage_attachments", "active_storage_blobs", column: "blob_id"
  add_foreign_key "active_storage_variant_records", "active_storage_blobs", column: "blob_id"
  add_foreign_key "agent_sessions", "projects"
  add_foreign_key "agent_sessions", "segments", column: "focus_segment_id"
  add_foreign_key "agent_sessions", "users", column: "decided_by_id"
  add_foreign_key "agent_sessions", "users", column: "requested_by_id"
  add_foreign_key "api_tokens", "users"
  add_foreign_key "api_tokens", "workspaces"
  add_foreign_key "approvals", "projects"
  add_foreign_key "approvals", "users", column: "decided_by_id"
  add_foreign_key "approvals", "workflow_step_runs"
  add_foreign_key "approvals", "workspaces"
  add_foreign_key "assets", "active_storage_blobs", column: "blob_id"
  add_foreign_key "assets", "workspaces"
  add_foreign_key "generations", "assets"
  add_foreign_key "generations", "segments"
  add_foreign_key "generations", "speakers"
  add_foreign_key "generations", "users", column: "requested_by_id"
  add_foreign_key "generations", "workspaces"
  add_foreign_key "invitations", "users", column: "invited_by_id"
  add_foreign_key "invitations", "workspaces"
  add_foreign_key "memberships", "users"
  add_foreign_key "memberships", "workspaces"
  add_foreign_key "processed_takes", "assets"
  add_foreign_key "processed_takes", "assets", column: "source_asset_id"
  add_foreign_key "processed_takes", "workspaces"
  add_foreign_key "project_revisions", "projects"
  add_foreign_key "project_revisions", "users", column: "author_id"
  add_foreign_key "projects", "workspaces"
  add_foreign_key "pronunciations", "workspaces"
  add_foreign_key "renders", "assets"
  add_foreign_key "renders", "project_revisions"
  add_foreign_key "renders", "projects"
  add_foreign_key "renders", "users", column: "requested_by_id"
  add_foreign_key "renders", "workspaces"
  add_foreign_key "segments", "assets", column: "uploaded_asset_id"
  add_foreign_key "segments", "generations", column: "current_generation_id"
  add_foreign_key "segments", "speakers"
  add_foreign_key "segments", "tracks"
  add_foreign_key "solid_queue_batch_executions", "solid_queue_batches", column: "batch_id", on_delete: :cascade
  add_foreign_key "solid_queue_batch_executions", "solid_queue_jobs", column: "job_id", on_delete: :cascade
  add_foreign_key "solid_queue_blocked_executions", "solid_queue_jobs", column: "job_id", on_delete: :cascade
  add_foreign_key "solid_queue_claimed_executions", "solid_queue_jobs", column: "job_id", on_delete: :cascade
  add_foreign_key "solid_queue_failed_executions", "solid_queue_jobs", column: "job_id", on_delete: :cascade
  add_foreign_key "solid_queue_ready_executions", "solid_queue_jobs", column: "job_id", on_delete: :cascade
  add_foreign_key "solid_queue_recurring_executions", "solid_queue_jobs", column: "job_id", on_delete: :cascade
  add_foreign_key "solid_queue_scheduled_executions", "solid_queue_jobs", column: "job_id", on_delete: :cascade
  add_foreign_key "speaker_voices", "speakers"
  add_foreign_key "speakers", "workspaces"
  add_foreign_key "tracks", "projects"
  add_foreign_key "usage_records", "agent_sessions"
  add_foreign_key "usage_records", "generations"
  add_foreign_key "usage_records", "projects"
  add_foreign_key "usage_records", "voice_previews"
  add_foreign_key "usage_records", "workspaces"
  add_foreign_key "voice_previews", "assets"
  add_foreign_key "voice_previews", "users", column: "requested_by_id"
  add_foreign_key "voice_previews", "workspaces"
  add_foreign_key "webhook_deliveries", "webhook_endpoints", on_delete: :cascade
  add_foreign_key "webhook_endpoints", "users", column: "created_by_id"
  add_foreign_key "webhook_endpoints", "workspaces"
  add_foreign_key "workflow_runs", "projects"
  add_foreign_key "workflow_runs", "users", column: "cancelled_by_id"
  add_foreign_key "workflow_runs", "users", column: "requested_by_id"
  add_foreign_key "workflow_runs", "workflows"
  add_foreign_key "workflow_runs", "workspaces"
  add_foreign_key "workflow_step_runs", "workflow_runs"
  add_foreign_key "workflows", "users", column: "created_by_id"
  add_foreign_key "workflows", "workspaces"
end
