import { useState } from "react";
import { Link, useParams } from "react-router";
import {
  useDiscardWorkflow,
  usePendingApprovals,
  useProjects,
  useSpeakers,
  useWorkflows,
  useWorkspaces,
} from "../api/queries.ts";
import type { Workflow } from "../api/types.ts";
import { ErrorNote } from "../components.tsx";
import { WorkflowEditor } from "../studio/workflow-editor.tsx";
import { OPERATIONS } from "../studio/workflow-steps.ts";

export function WorkflowsPage() {
  const { id = "" } = useParams();
  const workflows = useWorkflows(id);
  const speakers = useSpeakers(id);
  const canEdit = useWorkspaces().data?.find((workspace) => workspace.id === id)?.can_edit ?? false;
  const discard = useDiscardWorkflow(id);
  const [editing, setEditing] = useState<Workflow | "new" | null>(null);

  return (
    <>
      <header className="bar">
        <Link to="/" className="muted">
          Projects
        </Link>
        <h1>Workflows</h1>
      </header>
      <main className="home">
        <ErrorNote error={workflows.error ?? speakers.error ?? discard.error} />
        {editing ? (
          <WorkflowEditor
            key={editing === "new" ? "new" : editing.id}
            workspaceId={id}
            workflow={editing === "new" ? null : editing}
            speakers={speakers.data ?? []}
            onClose={() => setEditing(null)}
          />
        ) : (
          <>
            <PendingApprovals workspaceId={id} />
            {workflows.data?.length === 0 && (
              <p className="muted">
                A workflow repeats the same production steps on any project: effects, speech, a review and the
                export.
              </p>
            )}
            <ul className="workflow-list" aria-label="Workflows">
              {workflows.data?.map((workflow) => (
                <li key={workflow.id}>
                  <strong>{workflow.name}</strong>
                  {canEdit && (
                    <span className="workflow-actions">
                      <button type="button" onClick={() => setEditing(workflow)}>
                        Edit
                      </button>
                      <button
                        type="button"
                        className="quiet"
                        disabled={discard.isPending}
                        onClick={() => discard.mutate(workflow.id)}
                      >
                        Remove
                      </button>
                    </span>
                  )}
                  <p className="muted">
                    {workflow.steps.map(({ operation }) => OPERATIONS[operation]).join(", ")}
                  </p>
                </li>
              ))}
            </ul>
            {canEdit && (
              <div>
                <button type="button" className="primary" onClick={() => setEditing("new")}>
                  New workflow
                </button>
              </div>
            )}
          </>
        )}
      </main>
    </>
  );
}

function PendingApprovals({ workspaceId }: { workspaceId: string }) {
  const approvals = usePendingApprovals(workspaceId);
  const projects = useProjects(workspaceId);
  if (!approvals.data?.length) return <ErrorNote error={approvals.error} />;

  return (
    <section className="workspace" aria-label="Waiting for approval">
      <h2>Waiting for approval</h2>
      <ul className="project-list">
        {approvals.data.map(({ id, project_id, message }) => (
          <li key={id}>
            <Link to={`/projects/${project_id}`}>
              <span>{projects.data?.find((project) => project.id === project_id)?.name ?? "Project"}</span>
              <span className="muted">{message}</span>
            </Link>
          </li>
        ))}
      </ul>
    </section>
  );
}
