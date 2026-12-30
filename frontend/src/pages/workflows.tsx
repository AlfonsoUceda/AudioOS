import { useState } from "react";
import { useParams } from "react-router";
import { useDiscardWorkflow, useProjects, useSpeakers, useWorkflows, useWorkspaces } from "../api/queries.ts";
import type { Workflow } from "../api/types.ts";
import { ErrorNote } from "../components.tsx";
import { WorkflowEditor } from "../studio/workflow-editor.tsx";
import { OPERATIONS } from "../studio/workflow-steps.ts";
import { PendingApprovals } from "./home.tsx";

export function WorkflowsPage() {
  const { id = "" } = useParams();
  const workflows = useWorkflows(id);
  const speakers = useSpeakers(id);
  const projects = useProjects(id);
  const canEdit = useWorkspaces().data?.find((workspace) => workspace.id === id)?.can_edit ?? false;
  const discard = useDiscardWorkflow(id);
  const [editing, setEditing] = useState<Workflow | "new" | null>(null);

  return (
    <>
      <title>Workflows, AudioOS</title>
      <header className="page-head">
        <h1>Workflows</h1>
        <p>
          A workflow repeats the same production steps on any project: effects, speech, a review and the
          export.
        </p>
      </header>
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
          <PendingApprovals workspaceId={id} projects={projects.data ?? []} />
          {workflows.data?.length === 0 && (
            <div className="empty">
              <h2>No workflows yet</h2>
              <p>
                {canEdit
                  ? "Start with the usual way from text to a delivered file, and change its steps."
                  : "Workflows appear here when an editor creates one."}
              </p>
            </div>
          )}
          <ul className="workflow-list rows" aria-label="Workflows">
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
                <p>{workflow.steps.map(({ operation }) => OPERATIONS[operation]).join(", ")}</p>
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
    </>
  );
}
