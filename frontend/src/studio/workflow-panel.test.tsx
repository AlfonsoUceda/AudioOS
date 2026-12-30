import { QueryClient, QueryClientProvider } from "@tanstack/react-query";
import { cleanup, render, screen, waitFor } from "@testing-library/react";
import userEvent from "@testing-library/user-event";
import { MemoryRouter } from "react-router";
import { afterEach, beforeEach, expect, test, vi } from "vitest";
import type { Project, WorkflowRun, WorkflowStepRun } from "../api/types.ts";
import { useSession } from "../session.ts";
import { CanEdit } from "./permissions.ts";
import { WorkflowPanel } from "./workflow-panel.tsx";
import { newStep } from "./workflow-steps.ts";

const project: Project = {
  id: "p1",
  workspace_id: "w1",
  name: "Spot",
  revision: 3,
  can_edit: true,
  updated_at: "",
  tracks: [],
};
const speech: WorkflowStepRun = {
  ...newStep("generate_speech"),
  position: 1,
  status: "awaiting_approval",
  output: {},
  error: null,
};
const waiting: WorkflowRun = {
  id: "r1",
  workflow_name: "Deliver",
  status: "awaiting_approval",
  failed_steps: 0,
  created_at: "",
  steps: [speech],
  approval: {
    id: "a1",
    project_id: "p1",
    workflow_run_id: "r1",
    kind: "cost",
    message: "Generate audio for 2 segments (40 characters).",
    estimate: { cost_micros: 1_200 },
    revision_number: 3,
    created_at: "",
  },
};

const fetchMock = vi.fn<typeof fetch>();

function show(runs: WorkflowRun[], canEdit = true) {
  fetchMock.mockImplementation(async (url, init) => {
    const list = String(url).includes("/workflows?")
      ? [
          { id: "f1", name: "Deliver", steps: [], version: 1 },
          { id: "f2", name: "Polish", steps: [], version: 1 },
        ]
      : runs;
    return new Response(JSON.stringify({ data: init?.method === "GET" ? list : runs[0] }));
  });
  render(
    <QueryClientProvider client={new QueryClient()}>
      <MemoryRouter>
        <CanEdit value={canEdit}>
          <WorkflowPanel project={project} />
        </CanEdit>
      </MemoryRouter>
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

test("the chosen workflow runs on the project", async () => {
  show([]);

  await userEvent.selectOptions(await screen.findByLabelText("Workflow"), "Polish");
  await userEvent.click(screen.getByRole("button", { name: "Run on this project" }));
  const body = JSON.stringify({ workflow_run: { workflow_id: "f2" } });
  await waitFor(() => expect(posts()).toEqual([["/api/v1/projects/p1/workflow_runs", body]]));
});

test("a cost waits for a person, and no second run can start", async () => {
  show([waiting]);

  expect(await screen.findByText(/2 segments \(40 characters\)\. Expected price: \$0\.001\./)).toBeTruthy();
  expect(await screen.findByRole("button", { name: "Run on this project" })).toHaveProperty("disabled", true);
  expect(posts()).toEqual([]);

  await userEvent.click(screen.getByRole("button", { name: "Approve" }));
  await waitFor(() => expect(posts()).toEqual([["/api/v1/approvals/a1/approve", undefined]]));
});

test("a failed run says why and can continue", async () => {
  const error = { code: "generation_failed", message: "1 of 2 segments failed: Blocked" };
  show([{ ...waiting, status: "failed", approval: null, steps: [{ ...speech, status: "failed", error }] }]);

  expect(await screen.findByText(error.message)).toBeTruthy();
  await userEvent.click(screen.getByRole("button", { name: "Continue from the failed step" }));
  await waitFor(() => expect(posts()).toEqual([["/api/v1/workflow_runs/r1/retry", undefined]]));
});

test("a run that went on after a failure does not look like a clean success", async () => {
  show([{ ...waiting, status: "succeeded", approval: null, failed_steps: 1 }]);

  expect(await screen.findByText("Finished, but 1 step failed")).toBeTruthy();
});

test("a viewer sees the run but cannot decide", async () => {
  show([waiting], false);

  expect(await screen.findByText("Generate speech")).toBeTruthy();
  expect(screen.queryAllByRole("button")).toEqual([]);
});
