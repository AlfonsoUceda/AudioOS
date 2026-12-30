import { AudioOSError } from "./errors.ts";
import { type ClientOptions, Http, type List, poll, type WaitOptions } from "./http.ts";
import type * as T from "./types.ts";

const id = encodeURIComponent;
const MINUTE = 60_000;

/** An answer that says `failed` becomes an error, so nobody mistakes it for a result. */
async function finished<Work extends { status: T.WorkStatus; error: T.Failure | null }>(
  read: () => Promise<Work>,
  timeoutMs: number,
): Promise<Work & { asset_id: string }> {
  const work = await poll(read, ({ status }) => status === "succeeded" || status === "failed", timeoutMs);
  if (work.status === "failed") {
    throw new AudioOSError(work.error?.code ?? "unknown", work.error?.message ?? "The work failed.");
  }
  return work as Work & { asset_id: string };
}

/**
 * The AudioOS API for another application. A key reaches one workspace. It cannot do what only the
 * workspace's owner may do, or approve anything, so neither is here.
 */
export class AudioOS {
  readonly #http: Http;

  constructor(options: ClientOptions) {
    this.#http = new Http(options);
  }

  /** The workspace that the key belongs to. */
  async workspace(): Promise<T.Workspace> {
    const [workspace] = await this.#http.data<T.Workspace[]>("GET", "/workspaces");
    if (!workspace) throw new AudioOSError("not_found", "This key reaches no workspace.");
    return workspace;
  }

  /** The current month, unless dates such as `2026-12-31` are given. */
  usage(workspaceId: string, dates: { from?: string; to?: string } = {}): Promise<T.Usage> {
    return this.#http.data("GET", `/workspaces/${id(workspaceId)}/usage`, { query: dates });
  }

  /** The speech providers that can be used, with their models and voices. */
  providers(): Promise<T.Provider[]> {
    return this.#http.data("GET", "/providers");
  }

  effects(): Promise<T.EffectDefinition[]> {
    return this.#http.data("GET", "/effects");
  }

  readonly speakers = {
    list: (workspaceId: string): List<T.Speaker> =>
      this.#http.list(`/workspaces/${id(workspaceId)}/speakers`),

    get: (speakerId: string): Promise<T.Speaker> => this.#http.data("GET", `/speakers/${id(speakerId)}`),

    create: (
      workspaceId: string,
      speaker: { name: string; description?: string; voices?: T.Voice[] },
    ): Promise<T.Speaker> =>
      this.#http.data("POST", `/workspaces/${id(workspaceId)}/speakers`, { body: { speaker } }),

    setVoice: (speakerId: string, { provider, voice_id }: T.Voice): Promise<T.Speaker> =>
      this.#http.data("PUT", `/speakers/${id(speakerId)}/voices/${id(provider)}`, {
        body: { voice: { voice_id } },
      }),
  };

  /** How names and words are said, in every project of a workspace. */
  readonly pronunciations = {
    list: (workspaceId: string): List<T.Pronunciation> =>
      this.#http.list(`/workspaces/${id(workspaceId)}/pronunciations`),

    create: (
      workspaceId: string,
      pronunciation: { written: string; spoken: string },
    ): Promise<T.Pronunciation> =>
      this.#http.data("POST", `/workspaces/${id(workspaceId)}/pronunciations`, { body: { pronunciation } }),

    update: (
      pronunciationId: string,
      pronunciation: { written?: string; spoken?: string },
    ): Promise<T.Pronunciation> =>
      this.#http.data("PATCH", `/pronunciations/${id(pronunciationId)}`, { body: { pronunciation } }),

    remove: (pronunciationId: string): Promise<void> =>
      this.#http.nothing("DELETE", `/pronunciations/${id(pronunciationId)}`),
  };

  /** Lets a person hear a voice before choosing it. Costs money the first time, like any speech. */
  readonly voicePreviews = {
    /** Without a `text`, the voice says a sample in its language. The same request is paid for only once. */
    create: (workspaceId: string, voice_preview: T.Voice & { text?: string }): Promise<T.VoicePreview> =>
      this.#http.data("POST", `/workspaces/${id(workspaceId)}/voice_previews`, {
        body: { voice_preview },
        repeatable: true,
      }),

    get: (previewId: string): Promise<T.VoicePreview> =>
      this.#http.data("GET", `/voice_previews/${id(previewId)}`),

    /** Waits up to 10 minutes for the audio. Throws if it fails. */
    wait: (previewId: string, { timeoutMs = 10 * MINUTE }: WaitOptions = {}) =>
      finished(() => this.voicePreviews.get(previewId), timeoutMs),
  };

  readonly projects = {
    list: (workspaceId: string): List<T.Project> =>
      this.#http.list(`/workspaces/${id(workspaceId)}/projects`),

    /** With its tracks and segments. */
    get: (projectId: string): Promise<T.ProjectWithContent> =>
      this.#http.data("GET", `/projects/${id(projectId)}`),

    create: (workspaceId: string, project: { name: string; description?: string }): Promise<T.Project> =>
      this.#http.data("POST", `/workspaces/${id(workspaceId)}/projects`, { body: { project } }),

    update: (
      projectId: string,
      project: { name?: string; description?: string | null },
    ): Promise<T.Project> => this.#http.data("PATCH", `/projects/${id(projectId)}`, { body: { project } }),
  };

  readonly tracks = {
    create: (projectId: string, track: { name: string }): Promise<T.Track> =>
      this.#http.data("POST", `/projects/${id(projectId)}/tracks`, { body: { track } }),

    /** `duck_db` lowers it, such as music, while other tracks have sound. */
    update: (trackId: string, track: { name?: string; duck_db?: number }): Promise<T.Track> =>
      this.#http.data("PATCH", `/tracks/${id(trackId)}`, { body: { track } }),

    /** Counts from 1. A position past the end means the end. */
    move: (trackId: string, move: { position: number }): Promise<T.Track> =>
      this.#http.data("POST", `/tracks/${id(trackId)}/move`, { body: { move }, repeatable: true }),

    /** Replaces the list, which applies to every segment of the track after its own. */
    setEffects: (trackId: string, effects: T.EffectInput[]): Promise<T.Track> =>
      this.#http.data("PUT", `/tracks/${id(trackId)}/effects`, { body: { effects } }),

    /** Also removes its segments. Restoring an earlier revision brings them back. */
    remove: (trackId: string): Promise<void> => this.#http.nothing("DELETE", `/tracks/${id(trackId)}`),
  };

  readonly segments = {
    get: (segmentId: string): Promise<T.Segment> => this.#http.data("GET", `/segments/${id(segmentId)}`),

    /** Adds speech, or an uploaded file, at the end of the track unless it has a `position`. */
    create: (trackId: string, segment: T.SegmentInput): Promise<T.Segment> =>
      this.#http.data("POST", `/tracks/${id(trackId)}/segments`, { body: { segment } }),

    /** Adds up to 500 lines of speech as one revision, at the end unless there is a `position`. */
    addScript: (
      trackId: string,
      script: { lines: { text: string; speaker_id?: string | null }[]; position?: number },
    ): Promise<T.Segment[]> => this.#http.data("POST", `/tracks/${id(trackId)}/script`, { body: { script } }),

    /** The audio stays, and is `stale` until it is generated again. */
    update: (
      segmentId: string,
      segment: { text?: string; speaker_id?: string | null; pause_before_ms?: number | null },
    ): Promise<T.Segment> => this.#http.data("PATCH", `/segments/${id(segmentId)}`, { body: { segment } }),

    move: (segmentId: string, move: { position: number; track_id?: string }): Promise<T.Segment> =>
      this.#http.data("POST", `/segments/${id(segmentId)}/move`, { body: { move }, repeatable: true }),

    setEffects: (segmentId: string, effects: T.EffectInput[]): Promise<T.Segment> =>
      this.#http.data("PUT", `/segments/${id(segmentId)}/effects`, { body: { effects } }),

    remove: (segmentId: string): Promise<void> => this.#http.nothing("DELETE", `/segments/${id(segmentId)}`),
  };

  /** Speech for a segment. Every one is kept, and the newest that fits the text is used. */
  readonly generations = {
    /**
     * Asks for speech, which can cost money. It is never paid for twice when the SDK repeats the request.
     * Give an `idempotencyKey` of your own to also be safe when your program starts again.
     */
    create: (
      segmentId: string,
      generation: T.GenerationInput = {},
      { idempotencyKey = crypto.randomUUID() }: { idempotencyKey?: string } = {},
    ): Promise<T.Generation> =>
      this.#http.data("POST", `/segments/${id(segmentId)}/generations`, {
        body: { generation },
        headers: { "Idempotency-Key": idempotencyKey },
        repeatable: true,
      }),

    list: (segmentId: string): List<T.Generation> =>
      this.#http.list(`/segments/${id(segmentId)}/generations`),

    get: (generationId: string): Promise<T.Generation> =>
      this.#http.data("GET", `/generations/${id(generationId)}`),

    /** Waits up to 10 minutes for the audio. Throws if it fails. */
    wait: (generationId: string, { timeoutMs = 10 * MINUTE }: WaitOptions = {}) =>
      finished(() => this.generations.get(generationId), timeoutMs),

    /** Puts an earlier one back in use. */
    select: (generationId: string): Promise<T.Segment> =>
      this.#http.data("POST", `/generations/${id(generationId)}/select`, { repeatable: true }),
  };

  /** Exports of a project. */
  readonly renders = {
    /** Asking again for the same revision and settings returns the same export. */
    create: (projectId: string, render: T.RenderInput = {}): Promise<T.Render> =>
      this.#http.data("POST", `/projects/${id(projectId)}/renders`, { body: { render }, repeatable: true }),

    list: (projectId: string): List<T.Render> => this.#http.list(`/projects/${id(projectId)}/renders`),

    get: (renderId: string): Promise<T.Render> => this.#http.data("GET", `/renders/${id(renderId)}`),

    /** Waits up to an hour for the file. Throws if it fails. */
    wait: (renderId: string, { timeoutMs = 60 * MINUTE }: WaitOptions = {}) =>
      finished(() => this.renders.get(renderId), timeoutMs),

    subtitles: async (
      renderId: string,
      format: "srt" | "vtt",
      { track_id }: { track_id?: string } = {},
    ): Promise<string> =>
      (await this.#http.response(`/renders/${id(renderId)}/subtitles.${format}`, { track_id })).text(),
  };

  /** Audio files and other exports. */
  readonly assets = {
    /**
     * Uploads music, a sound or a recording: WAV, MP3, FLAC, OGG or M4A, up to 200 MB and an hour.
     * `terms` says under which licence it may be used.
     */
    upload: (
      workspaceId: string,
      file: Blob,
      { filename, terms }: { filename: string; terms?: string },
    ): Promise<T.Asset> => {
      const body = new FormData();
      body.set("file", file, filename);
      if (terms) body.set("terms", terms);
      return this.#http.data("POST", `/workspaces/${id(workspaceId)}/assets`, {
        body,
        timeoutMs: 10 * MINUTE,
      });
    },

    get: (assetId: string): Promise<T.Asset> => this.#http.data("GET", `/assets/${id(assetId)}`),

    /** The file. Use its `body` to save a large one without holding it in memory. */
    download: (assetId: string): Promise<Response> => this.#http.response(`/assets/${id(assetId)}/download`),
  };

  readonly revisions = {
    list: (projectId: string): List<T.Revision> => this.#http.list(`/projects/${id(projectId)}/revisions`),

    compare: (projectId: string, from: number, to: number): Promise<T.Comparison> =>
      this.#http.data("GET", `/projects/${id(projectId)}/revisions/compare`, { query: { from, to } }),

    /** Makes a new revision that is equal to an earlier one. */
    restore: (projectId: string, number: number): Promise<T.ProjectWithContent> =>
      this.#http.data("POST", `/projects/${id(projectId)}/revisions/${number}/restore`, { repeatable: true }),
  };

  readonly workflows = {
    list: (workspaceId: string): List<T.Workflow> =>
      this.#http.list(`/workspaces/${id(workspaceId)}/workflows`),

    get: (workflowId: string): Promise<T.Workflow> => this.#http.data("GET", `/workflows/${id(workflowId)}`),

    create: (
      workspaceId: string,
      workflow: { name: string; description?: string; steps: T.WorkflowStepInput[] },
    ): Promise<T.Workflow> =>
      this.#http.data("POST", `/workspaces/${id(workspaceId)}/workflows`, { body: { workflow } }),

    update: (
      workflowId: string,
      workflow: { name?: string; description?: string | null; steps?: T.WorkflowStepInput[] },
    ): Promise<T.Workflow> =>
      this.#http.data("PATCH", `/workflows/${id(workflowId)}`, { body: { workflow } }),

    remove: (workflowId: string): Promise<void> =>
      this.#http.nothing("DELETE", `/workflows/${id(workflowId)}`),
  };

  readonly workflowRuns = {
    start: (projectId: string, workflowId: string): Promise<T.WorkflowRun> =>
      this.#http.data("POST", `/projects/${id(projectId)}/workflow_runs`, {
        body: { workflow_run: { workflow_id: workflowId } },
      }),

    list: (projectId: string): List<T.WorkflowRun> =>
      this.#http.list(`/projects/${id(projectId)}/workflow_runs`),

    get: (runId: string): Promise<T.WorkflowRun> => this.#http.data("GET", `/workflow_runs/${id(runId)}`),

    /** Waits up to an hour until the run ends or a person has to approve something. See its `status`. */
    wait: (runId: string, { timeoutMs = 60 * MINUTE }: WaitOptions = {}): Promise<T.WorkflowRun> =>
      poll(
        () => this.workflowRuns.get(runId),
        ({ status }) => status !== "running",
        timeoutMs,
      ),

    /** Continues a failed run from the step that failed. */
    retry: (runId: string): Promise<T.WorkflowRun> =>
      this.#http.data("POST", `/workflow_runs/${id(runId)}/retry`),

    cancel: (runId: string): Promise<T.WorkflowRun> =>
      this.#http.data("POST", `/workflow_runs/${id(runId)}/cancel`),
  };

  /** What waits for a person, or was decided. Deciding takes a person, in the studio. */
  readonly approvals = {
    list: (workspaceId: string, { status }: { status?: T.Approval["status"] } = {}): List<T.Approval> =>
      this.#http.list(`/workspaces/${id(workspaceId)}/approvals`, { status }),
  };

  /** The language models the assistant can use, the default one first. Empty when there is no choice. */
  agentModels(): Promise<T.AgentModel[]> {
    return this.#http.data("GET", "/agent_models");
  }

  /** Requests to the assistant, in plain language. A person approves its plan in the studio. */
  readonly agentSessions = {
    create: (
      projectId: string,
      agent_session: { instruction: string; focus_segment_id?: string; model?: string },
    ): Promise<T.AgentSession> =>
      this.#http.data("POST", `/projects/${id(projectId)}/agent_sessions`, { body: { agent_session } }),

    list: (projectId: string): List<T.AgentSession> =>
      this.#http.list(`/projects/${id(projectId)}/agent_sessions`),

    get: (sessionId: string): Promise<T.AgentSession> =>
      this.#http.data("GET", `/agent_sessions/${id(sessionId)}`),

    /** Waits up to 10 minutes for the plan or the answer. See its `status`. */
    wait: (sessionId: string, { timeoutMs = 10 * MINUTE }: WaitOptions = {}): Promise<T.AgentSession> =>
      poll(
        () => this.agentSessions.get(sessionId),
        ({ status }) => status !== "planning",
        timeoutMs,
      ),
  };
}
