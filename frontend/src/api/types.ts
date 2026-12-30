export type GenerationStatus = "queued" | "processing" | "succeeded" | "failed";

export interface Workspace {
  id: string;
  name: string;
  can_edit: boolean;
}

export interface Voice {
  provider: string;
  voice_id: string;
}

export interface Speaker {
  id: string;
  name: string;
  voices: Voice[];
}

export interface Provider {
  name: string;
  voices: { id: string; name: string; language: string | null }[];
}

export interface Effect {
  type: string;
  params: Record<string, number>;
}

export interface EffectDefinition {
  type: string;
  params: Record<string, { default: number; min: number; max: number; step: number; unit: string | null }>;
}

export type ExportFormat = "wav" | "flac" | "mp3";

export interface Render {
  id: string;
  revision: number;
  status: GenerationStatus;
  settings: { format: ExportFormat; gap_ms: number; loudness_lufs: number | null };
  asset_id: string | null;
  error: { code: string; message: string } | null;
}

export interface Segment {
  id: string;
  track_id: string;
  position: number;
  text: string;
  speaker_id: string | null;
  audio_status: "missing" | "current" | "stale";
  /** The generated audio, without effects. */
  asset_id: string | null;
  current_generation_id: string | null;
  effects: Effect[];
  /** What a listener should hear: the audio in use, after its effects. */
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

/** Speech generated for one project with one model. The cost is null when the provider did not report it. */
export interface UsageRow {
  project_id: string;
  project_name: string;
  provider: string;
  model: string;
  calls: number;
  characters: number;
  cost_micros: number | null;
  cost_currency: string | null;
}

export interface Usage {
  from: string;
  to: string;
  rows: UsageRow[];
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

export interface AgentSession {
  id: string;
  instruction: string;
  status: "planning" | "answered" | "awaiting_approval" | "applied" | "rejected" | "outdated" | "failed";
  reply: string | null;
  steps: { tool: string; summary: string; warning: string | null }[];
  estimate: { generations?: number; characters?: number };
  changes: Comparison | null;
  result_revision_number: number | null;
  error: { code: string; message: string } | null;
}
