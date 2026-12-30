export type GenerationStatus = "queued" | "processing" | "succeeded" | "failed";

export interface Workspace {
  id: string;
  name: string;
  can_edit: boolean;
  /** Whether the user may invite and remove people, and set the spending limit. */
  can_manage: boolean;
}

export type AssignableRole = "editor" | "viewer";

export interface Member {
  id: string;
  name: string;
  email: string;
  role: "owner" | AssignableRole;
}

export interface Invitation {
  id: string;
  email: string;
  role: AssignableRole;
  expires_at: string;
  /** Only in the answer that creates it. */
  token?: string;
}

/** Lets another application use one workspace. */
export interface ApiKey {
  id: string;
  name: string;
  role: AssignableRole;
  expires_at: string | null;
  last_used_at: string | null;
}

export type WebhookEvent =
  | "generation.succeeded"
  | "generation.failed"
  | "render.succeeded"
  | "render.failed"
  | "workflow_run.awaiting_approval"
  | "workflow_run.succeeded"
  | "workflow_run.failed"
  | "workflow_run.rejected"
  | "workflow_run.cancelled";

/** An address of another application that is told when something happens in a workspace. */
export interface Webhook {
  id: string;
  url: string;
  events: WebhookEvent[];
  enabled: boolean;
  disabled_reason: "owner" | "failing" | "gone" | null;
}

export interface WebhookDelivery {
  id: string;
  event: WebhookEvent | "webhook.test";
  status: "pending" | "succeeded" | "failed";
  attempts: number;
  next_attempt_at: string | null;
  error: string | null;
  created_at: string;
}

/** What someone with an invitation link sees before joining. */
export interface InvitationOffer {
  workspace_name: string;
  invited_by: string;
  email: string;
  role: AssignableRole;
  has_account: boolean;
}

export interface Voice {
  provider: string;
  voice_id: string;
}

export interface Speaker {
  id: string;
  name: string;
  created_at: string;
  voices: Voice[];
}

/** How voices say a word, in every project of a workspace. */
export interface Pronunciation {
  id: string;
  written: string;
  /** Written the way it sounds. */
  spoken: string;
}

export interface VoicePreview {
  id: string;
  status: GenerationStatus;
  asset_id: string | null;
  error: { code: string; message: string } | null;
}

export interface Provider {
  name: string;
  voices: { id: string; name: string; language: string | null }[];
}

export interface Effect {
  type: string;
  params: Record<string, number>;
}

export type EffectTarget = "segment" | "track";

export interface EffectDefinition {
  type: string;
  /** Where it can be used. */
  targets: EffectTarget[];
  params: Record<string, { default: number; min: number; max: number; step: number; unit: string | null }>;
}

export type ExportFormat = "wav" | "flac" | "mp3";

/** One mixed file, or a ZIP with a file per track or per segment. */
export type ExportFiles = "mix" | "tracks" | "segments";

export interface ExportSettings {
  /** Missing in exports and workflows made before there was a choice. */
  files?: ExportFiles;
  format: ExportFormat;
  gap_ms: number;
  loudness_lufs: number | null;
}

export interface Render {
  id: string;
  revision: number;
  status: GenerationStatus;
  settings: ExportSettings;
  /** Whether subtitles in time with the mix can be downloaded. */
  has_subtitles: boolean;
  asset_id: string | null;
  error: { code: string; message: string } | null;
}

export interface Segment {
  id: string;
  track_id: string;
  position: number;
  /** Uploaded audio has no speaker or takes, and its text is only its name. */
  kind: "speech" | "audio";
  text: string;
  speaker_id: string | null;
  audio_status: "missing" | "current" | "stale";
  /** The generated or uploaded audio, without effects. */
  asset_id: string | null;
  current_generation_id: string | null;
  /** The silence before it. Null is the usual gap, or none for the first segment of a track. */
  pause_before_ms: number | null;
  effects: Effect[];
  /** What a listener should hear: the audio in use, after its effects and its track's. */
  playback: {
    status: "missing" | "processing" | "ready" | "failed";
    asset_id: string | null;
    duration_ms: number | null;
    error: { code: string; message: string } | null;
  };
  latest_generation: {
    id: string;
    status: GenerationStatus;
    error: { code: string; message: string } | null;
  } | null;
}

export interface Take {
  id: string;
  status: GenerationStatus;
  text: string;
  voice_id: string;
  asset_id: string | null;
  created_at: string;
}

export interface Track {
  id: string;
  name: string;
  /** How much it is lowered while tracks that are never lowered have sound. 0 is not at all. */
  duck_db: number;
  /** Applied to every segment, after its own. */
  effects: Effect[];
  segments: Segment[];
}

export interface ProjectSummary {
  id: string;
  workspace_id: string;
  name: string;
  revision: number;
  can_edit: boolean;
  updated_at: string;
}

export interface Project extends ProjectSummary {
  tracks: Track[];
}

/** Paid calls for one project with one model. Previews of voices have no project. The cost is null when it is unknown, and the characters for an assistant. */
export interface UsageRow {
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
  this_month: Spending;
}

/** In millionths of a US dollar. Reserved is the most that work in progress can still cost. */
export interface Spending {
  limit_micros: number | null;
  spent_micros: number;
  reserved_micros: number;
}

export interface Revision {
  number: number;
  operation: string;
  details: { restored_from?: number; agent_session_id?: string };
  created_at: string;
}

type Fields = Record<string, { from: unknown; to: unknown }>;

interface Changes<T> {
  added: (T & { id: string })[];
  removed: (T & { id: string })[];
  changed: { id: string; fields: Fields }[];
}

export interface Comparison {
  from: number;
  to: number;
  project: Fields;
  tracks: Changes<{ name: string }>;
  segments: Changes<{ text: string }>;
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
  instruction: string;
  status: "planning" | "answered" | "awaiting_approval" | "applied" | "rejected" | "outdated" | "failed";
  reply: string | null;
  /** The model that made the plan, if a language model did. */
  planner_version: string;
  steps: { tool: string; summary: string; warning: string | null }[];
  estimate: { generations?: number; characters?: number; cost_micros?: number | null };
  changes: Comparison | null;
  result_revision_number: number | null;
  error: { code: string; message: string } | null;
}

export type WorkflowFact = "segments" | "segments_to_generate" | "characters_to_generate";

interface StepOptions {
  condition: { fact: WorkflowFact; is: "more_than" | "at_most"; value: number } | null;
  on_failure: "stop" | "continue";
  retries: number;
}

export interface Selection {
  track?: string;
  speaker_id?: string;
}

export type WorkflowOperation =
  | { operation: "apply_effects"; params: { effects: Effect[]; only: Selection } }
  | {
      operation: "generate_speech";
      params: {
        provider: string | null;
        model: string | null;
        options: Record<string, number>;
        only: Selection;
      };
    }
  | { operation: "request_approval"; params: { message: string } }
  | { operation: "export"; params: ExportSettings };

export type WorkflowStep = WorkflowOperation & StepOptions;

export interface Workflow {
  id: string;
  name: string;
  description: string | null;
  steps: WorkflowStep[];
  version: number;
}

export interface Approval {
  id: string;
  project_id: string;
  workflow_run_id: string;
  kind: "review" | "cost";
  message: string;
  estimate: { cost_micros?: number | null };
  revision_number: number;
  created_at: string;
}

export type WorkflowStepRun = WorkflowStep & {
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
  output: { asset_id?: string };
  error: { code: string; message: string } | null;
};

export interface WorkflowRun {
  id: string;
  workflow_name: string;
  status: "running" | "awaiting_approval" | "succeeded" | "failed" | "rejected" | "cancelled";
  failed_steps: number;
  approval: Approval | null;
  steps: WorkflowStepRun[];
  created_at: string;
}
