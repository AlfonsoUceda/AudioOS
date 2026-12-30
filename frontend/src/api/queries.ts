import { queryOptions, useMutation, useQuery, useQueryClient } from "@tanstack/react-query";
import { useRef } from "react";
import { api, downloadAsset, saveAsset, saveSubtitles } from "./client.ts";
import type {
  AgentModel,
  AgentSession,
  ApiKey,
  Approval,
  AssignableRole,
  Comparison,
  Effect,
  EffectDefinition,
  EffectTarget,
  ExportSettings,
  Invitation,
  InvitationOffer,
  Member,
  Project,
  ProjectSummary,
  Pronunciation,
  Provider,
  Render,
  Revision,
  Segment,
  Speaker,
  Take,
  Track,
  Usage,
  Voice,
  VoicePreview,
  Webhook,
  WebhookDelivery,
  WebhookEvent,
  Workflow,
  WorkflowRun,
  Workspace,
} from "./types.ts";

export const isRunning = (segment: Segment) =>
  segment.latest_generation?.status === "queued" || segment.latest_generation?.status === "processing";

/** Work on the server will change this segment soon, so keep reloading it. */
const isSettling = (segment: Segment) => isRunning(segment) || segment.playback.status === "processing";

export const segmentsOf = (project: Project) => project.tracks.flatMap((track) => track.segments);

export const needsAudio = (segment: Segment) =>
  segment.audio_status !== "current" && segment.speaker_id !== null && !isRunning(segment);

export const useWorkspaces = () =>
  useQuery({ queryKey: ["workspaces"], queryFn: () => api<Workspace[]>("GET", "/workspaces?per_page=100") });

export const useProjects = (workspaceId: string) =>
  useQuery({
    queryKey: ["projects", workspaceId],
    queryFn: () => api<ProjectSummary[]>("GET", `/workspaces/${workspaceId}/projects?per_page=100`),
  });

export const useProject = (id: string) =>
  useQuery({
    queryKey: ["project", id],
    queryFn: () => api<Project>("GET", `/projects/${id}`),
    refetchInterval: ({ state }) => (state.data && segmentsOf(state.data).some(isSettling) ? 1000 : false),
  });

export const useSpeakers = (workspaceId: string) =>
  useQuery({
    queryKey: ["speakers", workspaceId],
    queryFn: () => api<Speaker[]>("GET", `/workspaces/${workspaceId}/speakers?per_page=100`),
  });

export const usePronunciations = (workspaceId: string) =>
  useQuery({
    queryKey: ["pronunciations", workspaceId],
    queryFn: () => api<Pronunciation[]>("GET", `/workspaces/${workspaceId}/pronunciations?per_page=100`),
  });

/** The current month. */
export const useUsage = (workspaceId: string) =>
  useQuery({
    queryKey: ["usage", workspaceId],
    queryFn: () => api<Usage>("GET", `/workspaces/${workspaceId}/usage`),
  });

export function useSetSpendingLimit(workspaceId: string) {
  const client = useQueryClient();
  return useMutation({
    mutationFn: (monthly_limit_micros: number | null) =>
      api<Workspace>("PATCH", `/workspaces/${workspaceId}`, { workspace: { monthly_limit_micros } }),
    onSettled: () => client.invalidateQueries({ queryKey: ["usage", workspaceId] }),
  });
}

export const useProviders = () =>
  useQuery({
    queryKey: ["providers"],
    queryFn: () => api<Provider[]>("GET", "/providers"),
    staleTime: Number.POSITIVE_INFINITY,
  });

export const useEffectCatalogue = () =>
  useQuery({
    queryKey: ["effects"],
    queryFn: () => api<EffectDefinition[]>("GET", "/effects"),
    staleTime: Number.POSITIVE_INFINITY,
  });

export const isRendering = ({ status }: Render) => status === "queued" || status === "processing";

export const useRenders = (projectId: string) =>
  useQuery({
    queryKey: ["renders", projectId],
    queryFn: () => api<Render[]>("GET", `/projects/${projectId}/renders?per_page=5`),
    refetchInterval: ({ state }) => (state.data?.some(isRendering) ? 1000 : false),
  });

export const useSaveAsset = () => useMutation({ mutationFn: saveAsset });
export const useSaveSubtitles = () => useMutation({ mutationFn: saveSubtitles });

// The project's revision number is part of the key, so history refreshes after every change.
export const useRevisions = (project: Project) =>
  useQuery({
    queryKey: ["revisions", project.id, project.revision],
    queryFn: () => api<Revision[]>("GET", `/projects/${project.id}/revisions?per_page=100`),
    placeholderData: (previous) => previous,
  });

export const useComparison = (projectId: string, from: number, to: number) =>
  useQuery({
    queryKey: ["comparison", projectId, from, to],
    queryFn: () => api<Comparison>("GET", `/projects/${projectId}/revisions/compare?from=${from}&to=${to}`),
    staleTime: Number.POSITIVE_INFINITY,
  });

// Assets never change, so one download is enough.
export const assetAudio = (assetId: string) =>
  queryOptions({
    queryKey: ["asset-audio", assetId],
    queryFn: () => downloadAsset(assetId),
    staleTime: Number.POSITIVE_INFINITY,
  });

const PREVIEW_TIMEOUT_MS = 150_000;

/** A voice saying a text, or a sample in its language. The server makes and charges each one only once. */
export const voicePreview = (workspaceId: string, voice_preview: Voice & { text?: string | undefined }) =>
  queryOptions({
    queryKey: ["voice-preview", workspaceId, voice_preview],
    queryFn: async () => {
      const giveUpAt = Date.now() + PREVIEW_TIMEOUT_MS;
      let preview = await api<VoicePreview>("POST", `/workspaces/${workspaceId}/voice_previews`, {
        voice_preview,
      });
      while (preview.status === "queued" || preview.status === "processing") {
        if (Date.now() > giveUpAt) throw new Error("The voice takes too long to answer. Try again later.");
        await new Promise((resolve) => setTimeout(resolve, 400));
        preview = await api<VoicePreview>("GET", `/voice_previews/${preview.id}`);
      }
      if (!preview.asset_id) throw new Error(preview.error?.message ?? "The voice could not be heard.");
      return downloadAsset(preview.asset_id);
    },
    staleTime: Number.POSITIVE_INFINITY,
    retry: false,
  });

/** The default model comes first. Empty when there is nothing to choose. */
export const useAgentModels = () =>
  useQuery({
    queryKey: ["agent-models"],
    queryFn: () => api<AgentModel[]>("GET", "/agent_models"),
    staleTime: Number.POSITIVE_INFINITY,
  });

export const useAgentSessions = (projectId: string) =>
  useQuery({
    queryKey: ["agent-sessions", projectId],
    queryFn: () => api<AgentSession[]>("GET", `/projects/${projectId}/agent_sessions`),
    refetchInterval: ({ state }) =>
      state.data?.some((session) => session.status === "planning") ? 1000 : false,
  });

export const useAssetAudio = (assetId: string) => useQuery(assetAudio(assetId));

// Keyed by the latest attempt, so a new take appears once it has finished.
export const useTakes = ({ id, latest_generation: latest }: Segment) =>
  useQuery({
    queryKey: ["takes", id, latest?.id, latest?.status],
    queryFn: () => api<Take[]>("GET", `/segments/${id}/generations?per_page=100`),
    placeholderData: (previous) => previous,
  });

export function useCreateWorkspace() {
  const client = useQueryClient();
  return useMutation({
    mutationFn: (name: string) => api<Workspace>("POST", "/workspaces", { workspace: { name } }),
    onSuccess: () => client.invalidateQueries({ queryKey: ["workspaces"] }),
  });
}

export function useCreateProject(workspaceId: string) {
  const client = useQueryClient();
  return useMutation({
    mutationFn: (name: string) =>
      api<ProjectSummary>("POST", `/workspaces/${workspaceId}/projects`, { project: { name } }),
    onSuccess: () => client.invalidateQueries({ queryKey: ["projects", workspaceId] }),
  });
}

export function useCreateSpeaker(workspaceId: string) {
  const client = useQueryClient();
  return useMutation({
    mutationFn: (speaker: { name: string; voices: Voice[] }) =>
      api<Speaker>("POST", `/workspaces/${workspaceId}/speakers`, { speaker }),
    onSuccess: () => client.invalidateQueries({ queryKey: ["speakers", workspaceId] }),
  });
}

export function useMapVoice(workspaceId: string) {
  const client = useQueryClient();
  return useMutation({
    mutationFn: ({ speakerId, provider, voice_id }: Voice & { speakerId: string }) =>
      api<Speaker>("PUT", `/speakers/${speakerId}/voices/${provider}`, { voice: { voice_id } }),
    onSettled: () => client.invalidateQueries({ queryKey: ["speakers", workspaceId] }),
  });
}

/** Changes an entry when it has an id, and otherwise adds one. */
export function useSavePronunciation(workspaceId: string) {
  const client = useQueryClient();
  return useMutation({
    mutationFn: ({ id, ...pronunciation }: { id?: string; written?: string; spoken: string }) =>
      track(
        id
          ? api<Pronunciation>("PATCH", `/pronunciations/${id}`, { pronunciation })
          : api<Pronunciation>("POST", `/workspaces/${workspaceId}/pronunciations`, { pronunciation }),
      ),
    onSuccess: () => client.invalidateQueries({ queryKey: ["pronunciations", workspaceId] }),
  });
}

export function useDiscardPronunciation(workspaceId: string) {
  const client = useQueryClient();
  return useMutation({
    mutationFn: (id: string) => track(api<void>("DELETE", `/pronunciations/${id}`)),
    onSettled: () => client.invalidateQueries({ queryKey: ["pronunciations", workspaceId] }),
  });
}

// Changes still on their way to the server. See useGenerate.
const pendingChanges = new Set<Promise<unknown>>();

function track<T>(change: Promise<T>): Promise<T> {
  pendingChanges.add(change);
  const forget = () => pendingChanges.delete(change);
  change.then(forget, forget);
  return change;
}

// Every change to a project's content reloads it, because each one creates a revision.
function useProjectChange<Input, Output>(projectId: string, change: (input: Input) => Promise<Output>) {
  const client = useQueryClient();
  return useMutation({
    mutationFn: (input: Input) => track(change(input)),
    onSettled: () => client.invalidateQueries({ queryKey: ["project", projectId] }),
  });
}

export const useCreateTrack = (projectId: string) =>
  useProjectChange(projectId, (name: string) =>
    api<Track>("POST", `/projects/${projectId}/tracks`, { track: { name } }),
  );

export const useUpdateTrack = (projectId: string, id: string) =>
  useProjectChange(projectId, (track: { name?: string; duck_db?: number }) =>
    api<Track>("PATCH", `/tracks/${id}`, { track }),
  );

export const useMoveTrack = (projectId: string, id: string) =>
  useProjectChange(projectId, (position: number) =>
    api<Track>("POST", `/tracks/${id}/move`, { move: { position } }),
  );

export const useDiscardTrack = (projectId: string, id: string) =>
  useProjectChange(projectId, () => api<void>("DELETE", `/tracks/${id}`));

export const useMoveSegment = (projectId: string, id: string) =>
  useProjectChange(projectId, (move: { position: number; track_id: string }) =>
    api<Segment>("POST", `/segments/${id}/move`, { move }),
  );

export const useSelectTake = (projectId: string) =>
  useProjectChange(projectId, (generationId: string) =>
    api<Segment>("POST", `/generations/${generationId}/select`),
  );

export const useCreateSegment = (projectId: string, trackId: string) =>
  useProjectChange(projectId, (segment: { text: string; speaker_id: string | null }) =>
    api<Segment>("POST", `/tracks/${trackId}/segments`, { segment }),
  );

export interface ScriptLine {
  text: string;
  speaker_id: string | null;
}

/** Adds many lines as one change. Positions count from 1. */
export const useAddScript = (projectId: string, trackId: string) =>
  useProjectChange(projectId, (script: { position: number; lines: ScriptLine[] }) =>
    api<Segment[]>("POST", `/tracks/${trackId}/script`, { script }),
  );

export interface AudioUpload {
  file: File;
  name: string;
  terms: string;
}

/** Uploads a file and adds it at the end of a track. */
export const useAddAudio = (projectId: string, workspaceId: string, trackId: string) =>
  useProjectChange(projectId, async ({ file, name, terms }: AudioUpload) => {
    const form = new FormData();
    form.set("file", file);
    form.set("terms", terms);
    const asset = await api<{ id: string }>("POST", `/workspaces/${workspaceId}/assets`, form);
    return api<Segment>("POST", `/tracks/${trackId}/segments`, {
      segment: { asset_id: asset.id, text: name },
    });
  });

export const useUpdateSegment = (projectId: string, id: string) =>
  useProjectChange(
    projectId,
    (segment: { text?: string; speaker_id?: string | null; pause_before_ms?: number | null }) =>
      api<Segment>("PATCH", `/segments/${id}`, { segment }),
  );

export function useSetEffects(projectId: string, target: EffectTarget, id: string) {
  // One at a time, so that the last change made is the last one saved.
  const previous = useRef<Promise<unknown>>(Promise.resolve());
  return useProjectChange(projectId, (effects: Effect[]) => {
    const save = () => api<Segment | Track>("PUT", `/${target}s/${id}/effects`, { effects });
    const change = previous.current.then(save, save);
    previous.current = change;
    return change;
  });
}

export const useDiscardSegment = (projectId: string, id: string) =>
  useProjectChange(projectId, () => api<void>("DELETE", `/segments/${id}`));

export const useRestoreRevision = (projectId: string) =>
  useProjectChange(projectId, (number: number) =>
    api<Project>("POST", `/projects/${projectId}/revisions/${number}/restore`),
  );

const requestGeneration = (segmentId: string) =>
  api("POST", `/segments/${segmentId}/generations`, undefined, { "Idempotency-Key": crypto.randomUUID() });

/**
 * Generates one segment or a list, or every segment that needs audio when no id is given.
 * Clicking a button also saves the text field that loses focus, so wait for that save first;
 * otherwise the audio would be made from the old text.
 */
export function useGenerate(projectId: string) {
  const client = useQueryClient();
  return useMutation({
    mutationFn: async (segments?: string | string[]) => {
      await Promise.all(pendingChanges);
      if (segments) {
        for (const id of [segments].flat()) await requestGeneration(id);
        return;
      }

      const project = await api<Project>("GET", `/projects/${projectId}`);
      for (const segment of segmentsOf(project).filter(needsAudio)) await requestGeneration(segment.id);
    },
    onSettled: () => client.invalidateQueries({ queryKey: ["project", projectId] }),
  });
}

/** Asks the agent for a plan. Waits for unsaved edits first, so the plan is made for the text on screen. */
export function useAskAgent(projectId: string) {
  const client = useQueryClient();
  return useMutation({
    mutationFn: async (agent_session: {
      instruction: string;
      focus_segment_id: string | null;
      model?: string;
    }) => {
      await Promise.all(pendingChanges);
      return api<AgentSession>("POST", `/projects/${projectId}/agent_sessions`, { agent_session });
    },
    onSettled: () => client.invalidateQueries({ queryKey: ["agent-sessions", projectId] }),
  });
}

export function useDecideOnPlan(projectId: string, sessionId: string) {
  const client = useQueryClient();
  return useMutation({
    mutationFn: async (decision: "approve" | "reject") => {
      await Promise.all(pendingChanges);
      return track(api<AgentSession>("POST", `/agent_sessions/${sessionId}/${decision}`));
    },
    // A plan can also export, or change a voice.
    onSettled: () =>
      Promise.all(
        ["agent-sessions", "project", "renders", "speakers"].map((key) =>
          client.invalidateQueries({ queryKey: key === "speakers" ? [key] : [key, projectId] }),
        ),
      ),
  });
}

interface ExportOptions extends ExportSettings {
  include_outdated: boolean;
}

export function useExport(projectId: string) {
  const client = useQueryClient();
  return useMutation({
    mutationFn: async (render: ExportOptions) => {
      await Promise.all(pendingChanges);
      return api<Render>("POST", `/projects/${projectId}/renders`, { render });
    },
    onSettled: () => client.invalidateQueries({ queryKey: ["renders", projectId] }),
  });
}

export const useWorkflows = (workspaceId: string) =>
  useQuery({
    queryKey: ["workflows", workspaceId],
    queryFn: () => api<Workflow[]>("GET", `/workspaces/${workspaceId}/workflows?per_page=100`),
  });

export type WorkflowDraft = Pick<Workflow, "name" | "steps">;

/** Creates a workflow, or changes the one with the given id. */
export function useSaveWorkflow(workspaceId: string) {
  const client = useQueryClient();
  return useMutation({
    mutationFn: ({ id, ...workflow }: WorkflowDraft & { id: string | null }) =>
      id
        ? api<Workflow>("PATCH", `/workflows/${id}`, { workflow })
        : api<Workflow>("POST", `/workspaces/${workspaceId}/workflows`, { workflow }),
    onSuccess: () => client.invalidateQueries({ queryKey: ["workflows", workspaceId] }),
  });
}

export function useDiscardWorkflow(workspaceId: string) {
  const client = useQueryClient();
  return useMutation({
    mutationFn: (id: string) => api<void>("DELETE", `/workflows/${id}`),
    onSettled: () => client.invalidateQueries({ queryKey: ["workflows", workspaceId] }),
  });
}

export const usePendingApprovals = (workspaceId: string) =>
  useQuery({
    queryKey: ["approvals", workspaceId],
    queryFn: () => api<Approval[]>("GET", `/workspaces/${workspaceId}/approvals?status=pending&per_page=100`),
  });

export const useWorkflowRuns = (projectId: string) =>
  useQuery({
    queryKey: ["workflow-runs", projectId],
    queryFn: () => api<WorkflowRun[]>("GET", `/projects/${projectId}/workflow_runs?per_page=5`),
    refetchInterval: ({ state }) => (state.data?.some(({ status }) => status === "running") ? 1000 : false),
  });

export type WorkflowAction =
  { start: string } | { approve: string } | { reject: string } | { cancel: string } | { retry: string };

const workflowRequest = (projectId: string, action: WorkflowAction) => {
  if ("start" in action)
    return api<WorkflowRun>("POST", `/projects/${projectId}/workflow_runs`, {
      workflow_run: { workflow_id: action.start },
    });
  if ("approve" in action) return api<WorkflowRun>("POST", `/approvals/${action.approve}/approve`);
  if ("reject" in action) return api<WorkflowRun>("POST", `/approvals/${action.reject}/reject`);
  if ("cancel" in action) return api<WorkflowRun>("POST", `/workflow_runs/${action.cancel}/cancel`);
  return api<WorkflowRun>("POST", `/workflow_runs/${action.retry}/retry`);
};

/** Waits for unsaved edits first, so a workflow works on the text on screen. */
export function useWorkflowAction(projectId: string) {
  const client = useQueryClient();
  return useMutation({
    mutationFn: async (action: WorkflowAction) => {
      await Promise.all(pendingChanges);
      return track(workflowRequest(projectId, action));
    },
    onSettled: () => client.invalidateQueries({ queryKey: ["workflow-runs", projectId] }),
  });
}

export const useMembers = (workspaceId: string) =>
  useQuery({
    queryKey: ["people", workspaceId, "members"],
    queryFn: () => api<Member[]>("GET", `/workspaces/${workspaceId}/memberships?per_page=100`),
  });

export const useInvitations = (workspaceId: string) =>
  useQuery({
    queryKey: ["people", workspaceId, "invitations"],
    queryFn: () => api<Invitation[]>("GET", `/workspaces/${workspaceId}/invitations?per_page=100`),
  });

function usePeopleChange<Input, Output>(workspaceId: string, change: (input: Input) => Promise<Output>) {
  const client = useQueryClient();
  return useMutation({
    mutationFn: change,
    onSettled: () => client.invalidateQueries({ queryKey: ["people", workspaceId] }),
  });
}

export const useInvite = (workspaceId: string) =>
  usePeopleChange(workspaceId, (invitation: { email: string; role: AssignableRole }) =>
    api<Invitation>("POST", `/workspaces/${workspaceId}/invitations`, { invitation }),
  );

export const useCancelInvitation = (workspaceId: string) =>
  usePeopleChange(workspaceId, (id: string) => api<void>("DELETE", `/invitations/${id}`));

export const useChangeRole = (workspaceId: string) =>
  usePeopleChange(workspaceId, ({ id, role }: { id: string; role: AssignableRole }) =>
    api<Member>("PATCH", `/memberships/${id}`, { membership: { role } }),
  );

export const useRemoveMember = (workspaceId: string) =>
  usePeopleChange(workspaceId, (id: string) => api<void>("DELETE", `/memberships/${id}`));

export const useApiKeys = (workspaceId: string) =>
  useQuery({
    queryKey: ["api-keys", workspaceId],
    queryFn: () => api<ApiKey[]>("GET", `/workspaces/${workspaceId}/api_keys?per_page=100`),
  });

function useKeyChange<Input, Output>(workspaceId: string, change: (input: Input) => Promise<Output>) {
  const client = useQueryClient();
  return useMutation({
    mutationFn: change,
    onSettled: () => client.invalidateQueries({ queryKey: ["api-keys", workspaceId] }),
  });
}

export const useCreateApiKey = (workspaceId: string) =>
  useKeyChange(workspaceId, (key: { name: string; role: AssignableRole; expires_on: string | null }) =>
    api<ApiKey & { token: string }>("POST", `/workspaces/${workspaceId}/api_keys`, { api_key: key }),
  );

export const useRevokeApiKey = (workspaceId: string) =>
  useKeyChange(workspaceId, (id: string) => api<void>("DELETE", `/api_keys/${id}`));

export const useWebhooks = (workspaceId: string) =>
  useQuery({
    queryKey: ["webhooks", workspaceId],
    queryFn: () => api<Webhook[]>("GET", `/workspaces/${workspaceId}/webhooks?per_page=100`),
  });

/** The latest messages, reloaded while one is still on its way. */
export const useWebhookDeliveries = (webhookId: string, enabled: boolean) =>
  useQuery({
    queryKey: ["webhook-deliveries", webhookId],
    queryFn: () => api<WebhookDelivery[]>("GET", `/webhooks/${webhookId}/deliveries?per_page=10`),
    enabled,
    refetchInterval: ({ state }) => (state.data?.some(({ status }) => status === "pending") ? 2000 : false),
  });

function useWebhookChange<Input, Output>(workspaceId: string, change: (input: Input) => Promise<Output>) {
  const client = useQueryClient();
  return useMutation({
    mutationFn: change,
    onSettled: () =>
      Promise.all([
        client.invalidateQueries({ queryKey: ["webhooks", workspaceId] }),
        client.invalidateQueries({ queryKey: ["webhook-deliveries"] }),
      ]),
  });
}

export const useCreateWebhook = (workspaceId: string) =>
  useWebhookChange(workspaceId, (webhook: { url: string; events: WebhookEvent[] }) =>
    api<Webhook & { secret: string }>("POST", `/workspaces/${workspaceId}/webhooks`, { webhook }),
  );

export const useToggleWebhook = (workspaceId: string) =>
  useWebhookChange(workspaceId, ({ id, enabled }: { id: string; enabled: boolean }) =>
    api<Webhook>("PATCH", `/webhooks/${id}`, { webhook: { enabled } }),
  );

export const useRemoveWebhook = (workspaceId: string) =>
  useWebhookChange(workspaceId, (id: string) => api<void>("DELETE", `/webhooks/${id}`));

export const useTestWebhook = (workspaceId: string) =>
  useWebhookChange(workspaceId, (id: string) => api<WebhookDelivery>("POST", `/webhooks/${id}/test`));

export const useSendAgain = (workspaceId: string) =>
  useWebhookChange(workspaceId, (id: string) =>
    api<WebhookDelivery>("POST", `/webhook_deliveries/${id}/retry`),
  );

// The token goes in the body, never in an address, because addresses end up in logs.
export const useInvitationOffer = (token: string) =>
  useQuery({
    queryKey: ["invitation", token],
    queryFn: () => api<InvitationOffer>("POST", "/invitations/lookup", { invitation: { token } }),
    staleTime: Number.POSITIVE_INFINITY,
  });

export function useAcceptInvitation(token: string) {
  const client = useQueryClient();
  return useMutation({
    /** The answer has a token to sign in with only when an account was created. */
    mutationFn: (name: string | null) =>
      api<{ token: string | null }>("POST", "/invitations/accept", { invitation: { token, name } }),
    onSuccess: () => client.invalidateQueries({ queryKey: ["workspaces"] }),
  });
}
