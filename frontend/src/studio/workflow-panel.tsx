import { useQueryClient } from "@tanstack/react-query";
import { useEffect, useState } from "react";
import { Link } from "react-router";
import { useSaveAsset, useWorkflowAction, useWorkflowRuns, useWorkflows } from "../api/queries.ts";
import type { Project, WorkflowRun, WorkflowStepRun } from "../api/types.ts";
import { ErrorNote } from "../components.tsx";
import { priceNote } from "../money.ts";
import { useCanEdit } from "./permissions.ts";
import { OPERATIONS } from "./workflow-steps.ts";

const RUN_STATUS: Record<WorkflowRun["status"], string> = {
  running: "Running",
  awaiting_approval: "Waiting for approval",
  succeeded: "Finished",
  failed: "Stopped by a problem",
  rejected: "Rejected",
  cancelled: "Cancelled",
};

const STEP_STATUS: Record<WorkflowStepRun["status"], string> = {
  pending: "Not started",
  running: "Running",
  awaiting_approval: "Needs approval",
  succeeded: "Done",
  skipped: "Skipped",
  failed: "Failed",
  rejected: "Rejected",
  cancelled: "Cancelled",
};

const outcome = ({ status, failed_steps }: WorkflowRun) =>
  status === "succeeded" && failed_steps > 0
    ? `Finished, but ${failed_steps} ${failed_steps === 1 ? "step" : "steps"} failed`
    : RUN_STATUS[status];

export function WorkflowPanel({ project }: { project: Project }) {
  const workflows = useWorkflows(project.workspace_id);
  const runs = useWorkflowRuns(project.id);
  const act = useWorkflowAction(project.id);
  const [chosen, setChosen] = useState("");
  const [latest, ...earlier] = runs.data ?? [];
  const canEdit = useCanEdit();
  useProjectReload(project.id, latest);

  const active = latest?.status === "running" || latest?.status === "awaiting_approval";
  const list = workflows.data ?? [];
  const workflow = list.find(({ id }) => id === chosen) ?? list[0];
  const manage = `/workspaces/${project.workspace_id}/workflows`;

  return (
    <section aria-label="Workflows">
      <div className="tool-head">
        <h2>Workflows</h2>
        {canEdit && <Link to={manage}>Manage</Link>}
      </div>
      <ErrorNote error={workflows.error ?? runs.error} />
      {workflows.data?.length === 0 && canEdit && (
        <p className="muted">Create a workflow to repeat the same production steps on any project.</p>
      )}
      {workflow && canEdit && (
        <div className="workflow-start">
          <label>
            <span>Workflow</span>
            <select value={workflow.id} onChange={(event) => setChosen(event.target.value)}>
              {list.map(({ id, name }) => (
                <option key={id} value={id}>
                  {name}
                </option>
              ))}
            </select>
          </label>
          <button
            type="button"
            disabled={active || act.isPending}
            onClick={() => act.mutate({ start: workflow.id })}
          >
            Run on this project
          </button>
        </div>
      )}
      {!canEdit && runs.data && !latest && <p className="muted">No workflow has run on this project.</p>}
      <ErrorNote error={act.error} />
      {latest && <LatestRun run={latest} act={act} />}
      {earlier.length > 0 && (
        <details>
          <summary className="muted">Earlier runs</summary>
          <ul className="agent-earlier">
            {earlier.map((run) => (
              <li key={run.id}>
                <span>{run.workflow_name}</span>
                <span className="muted">{outcome(run)}</span>
              </li>
            ))}
          </ul>
        </details>
      )}
    </section>
  );
}

/** A run changes the project on the server, so reload the project whenever the run moves on. */
function useProjectReload(projectId: string, run: WorkflowRun | undefined) {
  const client = useQueryClient();
  const progress = run && [run.id, run.status, ...run.steps.map(({ status }) => status)].join();
  // biome-ignore lint/correctness/useExhaustiveDependencies: progress is what triggers the reload.
  useEffect(() => {
    for (const key of ["project", "renders"]) client.invalidateQueries({ queryKey: [key, projectId] });
  }, [client, projectId, progress]);
}

interface LatestProps {
  run: WorkflowRun;
  act: ReturnType<typeof useWorkflowAction>;
}

function LatestRun({ run, act }: LatestProps) {
  const save = useSaveAsset();
  const canEdit = useCanEdit();
  const { approval, status } = run;

  return (
    <article className="agent-session" data-status={status} aria-live="polite">
      <p className="agent-instruction">{run.workflow_name}</p>
      <p className="muted">{outcome(run)}</p>
      <ol className="workflow-steps">
        {run.steps.map((step) => (
          <li key={step.position} data-status={step.status}>
            <span>{OPERATIONS[step.operation]}</span>
            {step.operation === "export" && step.output.asset_id ? (
              <button type="button" onClick={() => save.mutate(step.output.asset_id as string)}>
                Download
              </button>
            ) : (
              <span className="muted">{STEP_STATUS[step.status]}</span>
            )}
            {step.error && <span className="error">{step.error.message}</span>}
          </li>
        ))}
      </ol>
      {approval && (
        <p>
          {approval.message}
          {approval.kind === "cost" && ` ${priceNote(approval.estimate)}`}
        </p>
      )}
      {canEdit && (
        <div className="workflow-actions">
          {approval && (
            <>
              <button
                type="button"
                className="primary"
                disabled={act.isPending}
                onClick={() => act.mutate({ approve: approval.id })}
              >
                Approve
              </button>
              <button
                type="button"
                disabled={act.isPending}
                onClick={() => act.mutate({ reject: approval.id })}
              >
                Reject
              </button>
            </>
          )}
          {status === "running" && (
            <button type="button" disabled={act.isPending} onClick={() => act.mutate({ cancel: run.id })}>
              Cancel
            </button>
          )}
          {status === "failed" && (
            <button type="button" disabled={act.isPending} onClick={() => act.mutate({ retry: run.id })}>
              Continue from the failed step
            </button>
          )}
        </div>
      )}
      <ErrorNote error={save.error} />
    </article>
  );
}
