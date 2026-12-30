// The API's own field names, as documented in docs/API.md.

export interface Failure {
  code: string;
  message: string;
}

export type WorkStatus = "queued" | "processing" | "succeeded" | "failed";

export interface Workspace {
  id: string;
  name: string;
  monthly_limit_micros: number | null;
  can_edit: boolean;
  can_manage: boolean;
  created_at: string;
}

/** In millionths of `cost_currency`. The cost is null when it is unknown, and the characters for the assistant. */
export interface UsageRow {
  /** Null for previews of voices, which have no project. */
  project_id: string | null;
  project_name: string | null;
  provider: string;
  model: string;
  calls: number;
  characters: number | null;
  cost_micros: number | null;
  cost_currency: string | null;
}

export interface Usage {
  from: string;
  to: string;
  rows: UsageRow[];
  /** In millionths of a US dollar. */
  this_month: { limit_micros: number | null; spent_micros: number; reserved_micros: number };
}

export interface NumberOption {
  default: number;
  min: number;
  max: number;
}

export interface Provider {
  name: string;
  models: {
    id: string;
    operations: string[];
    max_characters: number | null;
    max_bytes: number | null;
    options: Record<string, NumberOption>;
  }[];
  voices: { id: string; name: string; language: string | null }[];
}

export interface Voice {
  provider: string;
  voice_id: string;
}

export interface Speaker {
  id: string;
  workspace_id: string;
  name: string;
  description: string | null;
  voices: Voice[];
  created_at: string;
}

/** Voices say `spoken` wherever a text has the word `written`. Used by speech generated from then on. */
export interface Pronunciation {
  id: string;
  workspace_id: string;
  written: string;
  spoken: string;
  created_at: string;
  updated_at: string;
}

/** A short text said by a voice, to hear it before choosing. */
export interface VoicePreview {
  id: string;
  workspace_id: string;
  status: WorkStatus;
  provider: string;
  voice_id: string;
  text: string;
  asset_id: string | null;
  error: Failure | null;
  created_at: string;
}

export interface Effect {
  type: string;
  params: Record<string, number>;
}

/** Parameters left out take their default. */
export interface EffectInput {
  type: string;
  params?: Record<string, number>;
}

export interface EffectDefinition {
  type: string;
  targets: ("segment" | "track")[];
  params: Record<string, NumberOption & { step: number; unit: string | null }>;
}

export interface Project {
  id: string;
  workspace_id: string;
  name: string;
  description: string | null;
  /** The number of its latest revision. */
  revision: number;
  can_edit: boolean;
  created_at: string;
  updated_at: string;
}

export interface Track {
  id: string;
  project_id: string;
  name: string;
  position: number;
  /** Decibels, from 0 to 40, to lower it by while tracks at 0 have sound. */
  duck_db: number;
  /** Applied to every segment, after its own. */
  effects: Effect[];
}

/** Speech, or a file from `assets.upload`. Without a `text`, a file keeps its own name. */
export type SegmentInput = ({ text: string; speaker_id?: string } | { asset_id: string; text?: string }) & {
  pause_before_ms?: number;
  /** Counts from 1. */
  position?: number;
};

export interface Segment {
  id: string;
  track_id: string;
  position: number;
  /** An `audio` segment plays an uploaded file. It has no speaker, and its text is only its name. */
  kind: "speech" | "audio";
  text: string;
  speaker_id: string | null;
  /** `stale` means that the audio no longer matches the text or the speaker. */
  audio_status: "missing" | "current" | "stale";
  current_generation_id: string | null;
  /** The silence before it. Null is the export's gap, or none for the first segment of a track. */
  pause_before_ms: number | null;
  /** The generated or uploaded audio, without effects. */
  asset_id: string | null;
  effects: Effect[];
  /** What a listener should hear, after all effects. */
  playback: {
    status: "missing" | "processing" | "ready" | "failed";
    asset_id: string | null;
    duration_ms: number | null;
    error: Failure | null;
  };
  latest_generation: { id: string; status: WorkStatus; error: Failure | null } | null;
}

export interface ProjectWithContent extends Project {
  tracks: (Track & { segments: Segment[] })[];
}

/** One attempt to produce audio for a segment. */
export interface Generation {
  id: string;
  segment_id: string;
  speaker_id: string;
  status: WorkStatus;
  text: string;
  /** What the provider was asked to say, where pronunciations made it differ from `text`. */
  spoken_text: string | null;
  provider: string;
  model: string;
  model_version: string | null;
  voice_id: string;
  options: Record<string, number>;
  attempts: number;
  asset_id: string | null;
  /** In millionths of `cost_currency`, or null when it is unknown. */
  cost_micros: number | null;
  cost_currency: string | null;
  provider_latency_ms: number | null;
  error: Failure | null;
  created_at: string;
  started_at: string | null;
  finished_at: string | null;
}

/** Without a provider, the first one that has a voice for the speaker and accepts the request is used. */
export interface GenerationInput {
  provider?: string;
  model?: string;
  options?: Record<string, number>;
}

export interface ExportSettings {
  /** One mixed file, or a ZIP with a file per track or segment. Missing in older exports, which are a mix. */
  files?: "mix" | "tracks" | "segments";
  format: "wav" | "flac" | "mp3";
  gap_ms: number;
  loudness_lufs: number | null;
}

export interface RenderInput extends Partial<ExportSettings> {
  /** The latest revision, unless another one is named. */
  revision?: number;
  /** Accept audio that no longer matches its text or speaker. */
  include_outdated?: boolean;
}

export interface Render {
  id: string;
  project_id: string;
  revision: number;
  status: WorkStatus;
  settings: ExportSettings;
  has_subtitles: boolean;
  asset_id: string | null;
  error: Failure | null;
  created_at: string;
  started_at: string | null;
  finished_at: string | null;
}

export interface Asset {
  id: string;
  workspace_id: string;
  kind: string;
  /** `application/zip` for exports with several files. The audio fields then describe the files inside. */
  mime_type: string;
  codec: string;
  duration_ms: number;
  sample_rate: number;
  channels: number;
  byte_size: number;
  sha256: string;
  provenance: Record<string, unknown>;
  licensing: Record<string, unknown>;
  download_path: string;
  created_at: string;
}

export interface Revision {
  id: string;
  project_id: string;
  number: number;
  operation: string;
  details: Record<string, unknown>;
  author_id: string;
  created_at: string;
}

type FieldChanges = Record<string, { from: unknown; to: unknown }>;

interface RecordChanges {
  added: ({ id: string } & Record<string, unknown>)[];
  removed: ({ id: string } & Record<string, unknown>)[];
  changed: { id: string; fields: FieldChanges }[];
}

export interface Comparison {
  from: number;
  to: number;
  project: FieldChanges;
  tracks: RecordChanges;
  segments: RecordChanges;
}

/** Limits a step to a track, by name, a speaker, or both. */
export interface Selection {
  track?: string;
  speaker_id?: string;
}

interface StepOptions {
  condition?: {
    fact: "segments" | "segments_to_generate" | "characters_to_generate";
    is: "more_than" | "at_most";
    value: number;
  } | null;
  on_failure?: "stop" | "continue";
  retries?: number;
}

export type WorkflowStepInput = StepOptions &
  (
    | { operation: "apply_effects"; params: { effects: EffectInput[]; only?: Selection } }
    | { operation: "generate_speech"; params?: GenerationInput & { only?: Selection } }
    | { operation: "request_approval"; params: { message: string } }
    | { operation: "export"; params?: Partial<ExportSettings> }
  );

export interface WorkflowStep extends Required<StepOptions> {
  operation: WorkflowStepInput["operation"];
  params: Record<string, unknown>;
}

export interface Workflow {
  id: string;
  workspace_id: string;
  name: string;
  description: string | null;
  steps: WorkflowStep[];
  version: number;
  created_by_id: string;
  created_at: string;
  updated_at: string;
}

/** What approving would generate. The price is in millionths of a US dollar, and null when unknown. */
export interface Estimate {
  generations?: number;
  characters?: number;
  cost_micros?: number | null;
}

export interface Approval {
  id: string;
  project_id: string;
  workflow_run_id: string;
  kind: "review" | "cost";
  message: string;
  estimate: Estimate;
  segment_ids: string[];
  revision_number: number;
  status: "pending" | "approved" | "rejected" | "outdated" | "cancelled";
  decided_by_id: string | null;
  decided_at: string | null;
  note: string | null;
  created_at: string;
}

export interface WorkflowStepRun extends WorkflowStep {
  position: number;
  status:
    | "pending"
    | "running"
    | "awaiting_approval"
    | "succeeded"
    | "skipped"
    | "failed"
    | "rejected"
    | "cancelled";
  attempts: number;
  output: {
    segments?: number;
    generation_ids?: string[];
    render_id?: string;
    revision?: number;
    asset_id?: string;
  };
  error: Failure | null;
  started_at: string | null;
  finished_at: string | null;
}

export interface WorkflowRun {
  id: string;
  project_id: string;
  workflow_id: string;
  workflow_name: string;
  workflow_version: number;
  status: "running" | "awaiting_approval" | "succeeded" | "failed" | "rejected" | "cancelled";
  /** Includes failures that the workflow was told to continue after. */
  failed_steps: number;
  /** What a person has to decide, while the run waits for it. */
  approval: Approval | null;
  steps: WorkflowStepRun[];
  requested_by_id: string;
  cancelled_by_id: string | null;
  created_at: string;
  finished_at: string | null;
}

/** A language model the assistant can use. */
export interface AgentModel {
  id: string;
  name: string;
  /** How it compares with the others. */
  note: string | null;
}

export interface AgentSession {
  id: string;
  project_id: string;
  requested_by_id: string;
  instruction: string;
  focus_segment_id: string | null;
  status: "planning" | "answered" | "awaiting_approval" | "applied" | "rejected" | "outdated" | "failed";
  planner: string;
  planner_version: string;
  base_revision_number: number | null;
  reply: string | null;
  steps: { tool: string; summary: string; warning: string | null }[];
  estimate: Estimate;
  changes: Comparison | null;
  result_revision_number: number | null;
  generation_ids: string[];
  decided_by_id: string | null;
  decided_at: string | null;
  error: Failure | null;
  created_at: string;
}
