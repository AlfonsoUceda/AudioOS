import { QueryClient, QueryClientProvider } from "@tanstack/react-query";
import { cleanup, render, screen, waitFor } from "@testing-library/react";
import userEvent from "@testing-library/user-event";
import { afterEach, beforeEach, expect, test, vi } from "vitest";
import type { AgentModel, AgentSession, Project } from "../api/types.ts";
import { useSession } from "../session.ts";
import { AgentPanel } from "./agent-panel.tsx";

const none = { added: [], removed: [], changed: [] };
const project: Project = {
  id: "p1",
  workspace_id: "w1",
  can_edit: true,
  name: "Spot",
  revision: 3,
  updated_at: "",
  tracks: [
    {
      duck_db: 0,
      effects: [],
      id: "t1",
      name: "Voice",
      segments: [
        {
          id: "s1",
          track_id: "t1",
          kind: "speech",
          position: 1,
          text: "Open on Sunday",
          speaker_id: "ana",
          audio_status: "current",
          current_generation_id: null,
          pause_before_ms: null,
          effects: [],
          asset_id: null,
          playback: { status: "missing", asset_id: null, duration_ms: null, error: null },
          latest_generation: null,
        },
      ],
    },
  ],
};
const plan: AgentSession = {
  id: "a1",
  instruction: "Change it",
  status: "awaiting_approval",
  reply: null,
  planner_version: "1",
  steps: [
    { tool: "x", summary: "Change the text of segment 1", warning: null },
    { tool: "y", summary: "Use the voice bass for Ana", warning: "This applies to every project." },
  ],
  estimate: { generations: 1, characters: 14 },
  changes: {
    from: 3,
    to: 4,
    project: {},
    tracks: none,
    segments: {
      added: [],
      removed: [],
      changed: [
        {
          id: "s1",
          fields: {
            text: { from: "Open on Sunday", to: "Open on Monday" },
            speaker_id: { from: "ana", to: "tom" },
            effects: { from: [], to: [{ type: "noise_reduction", params: {} }] },
          },
        },
      ],
    },
  },
  result_revision_number: null,
  error: null,
};

const fetchMock = vi.fn<typeof fetch>();
const json = (body: unknown, status = 200) => new Response(JSON.stringify(body), { status });

function show(sessions: AgentSession[], models: AgentModel[] = []) {
  fetchMock.mockImplementation(async (url, init) => {
    if (String(url).endsWith("/agent_models")) return json({ data: models });
    return json({ data: init?.method === "GET" ? sessions : sessions[0] });
  });
  render(
    <QueryClientProvider client={new QueryClient()}>
      <AgentPanel
        project={project}
        speakers={[
          { id: "ana", name: "Ana", created_at: "", voices: [] },
          { id: "tom", name: "Tomás", created_at: "", voices: [] },
        ]}
      />
    </QueryClientProvider>,
  );
}

const posts = () =>
  fetchMock.mock.calls.filter(([, init]) => init?.method === "POST").map(([url, init]) => [url, init?.body]);

beforeEach(() => {
  fetchMock.mockReset();
  vi.stubGlobal("fetch", fetchMock);
  useSession.getState().signIn("token");
});
afterEach(cleanup);

test("a waiting plan shows its effects, and applies only when asked", async () => {
  show([plan]);

  expect(await screen.findByText("“Open on Sunday”")).toBeTruthy();
  expect(screen.getByText("“Open on Monday”")).toBeTruthy();
  expect(screen.getByText("Speaker: Ana to Tomás")).toBeTruthy();
  expect(screen.getByText("Effects: none to noise reduction")).toBeTruthy();
  expect(screen.getByText("This applies to every project.")).toBeTruthy();
  expect(screen.getByText(/Generates 1 take, 14 characters/)).toBeTruthy();
  expect(posts()).toEqual([]);

  await userEvent.click(screen.getByRole("button", { name: "Apply" }));
  await waitFor(() => expect(posts()).toEqual([["/api/v1/agent_sessions/a1/approve", undefined]]));
});

test("an instruction is sent with the chosen segment", async () => {
  show([]);

  await userEvent.type(screen.getByLabelText("What should change?"), "Remove this segment");
  await userEvent.selectOptions(screen.getByLabelText("“This segment” means"), "s1");
  await userEvent.click(screen.getByRole("button", { name: "Plan the change" }));

  const agent_session = { instruction: "Remove this segment", focus_segment_id: "s1" };
  await waitFor(() =>
    expect(posts()).toEqual([["/api/v1/projects/p1/agent_sessions", JSON.stringify({ agent_session })]]),
  );
});

test("another model can be chosen, and the plan says which one made it", async () => {
  show(
    [{ ...plan, planner_version: "small" }],
    [
      { id: "big", name: "Big", note: "most capable" },
      { id: "small", name: "Small", note: null },
    ],
  );

  const choice = await screen.findByLabelText<HTMLSelectElement>("Model");
  expect(choice.value).toBe("big");
  expect(await screen.findByText(", Small")).toBeTruthy();

  await userEvent.type(screen.getByLabelText("What should change?"), "Shorten it");
  await userEvent.selectOptions(choice, "small");
  await userEvent.click(screen.getByRole("button", { name: "Plan the change" }));
  const agent_session = { instruction: "Shorten it", focus_segment_id: null, model: "small" };
  await waitFor(() =>
    expect(posts()).toEqual([["/api/v1/projects/p1/agent_sessions", JSON.stringify({ agent_session })]]),
  );
});

test("a finished request offers nothing to decide", async () => {
  show([{ ...plan, status: "applied", result_revision_number: 4 }]);

  expect(await screen.findByText("Revision 4")).toBeTruthy();
  expect(screen.queryByRole("button", { name: "Apply" })).toBeNull();
});

test("a failed request says why", async () => {
  show([
    {
      ...plan,
      status: "failed",
      steps: [],
      changes: null,
      error: { code: "speaker_missing", message: "Assign a speaker to the segment first." },
    },
  ]);

  expect(await screen.findByText("Assign a speaker to the segment first.")).toBeTruthy();
});
