import { useState } from "react";
import { useComparison, useRestoreRevision, useRevisions } from "../api/queries.ts";
import type { Comparison, Project, Revision } from "../api/types.ts";
import { ErrorNote, excerpt } from "../components.tsx";
import { useCanEdit } from "./permissions.ts";

const LABELS: Record<string, string> = {
  "project.created": "Project created",
  "project.updated": "Project details edited",
  "project.restored": "Restored",
  "track.created": "Track added",
  "track.updated": "Track edited",
  "track.moved": "Track moved",
  "track.effects_changed": "Track effects changed",
  "track.discarded": "Track removed",
  "segment.moved": "Segment moved",
  "generation.selected": "Take chosen",
  "script.added": "Script added",
  "segment.created": "Segment added",
  "segment.updated": "Segment edited",
  "segment.effects_changed": "Effects changed",
  "segment.discarded": "Segment removed",
  "generation.completed": "Audio generated",
  "agent.applied": "Edited by the assistant",
  "workflow.effects_applied": "Effects by a workflow",
};

const describe = (revision: Revision) =>
  revision.details.restored_from
    ? `Restored revision ${revision.details.restored_from}`
    : (LABELS[revision.operation] ?? revision.operation);

export function HistoryPanel({ project }: { project: Project }) {
  const revisions = useRevisions(project);
  const [selected, setSelected] = useState<number | null>(null);

  return (
    <section aria-label="History">
      <h2>History</h2>
      <ErrorNote error={revisions.error} />
      <ol className="history">
        {revisions.data?.map((revision) => {
          const isHead = revision.number === project.revision;
          return (
            <li key={revision.number}>
              <button
                type="button"
                className="revision"
                aria-expanded={selected === revision.number}
                disabled={isHead}
                onClick={() => setSelected(selected === revision.number ? null : revision.number)}
              >
                <span className="number">{revision.number}</span>
                <span>{describe(revision)}</span>
                <span className="muted">
                  {isHead
                    ? "Now"
                    : new Date(revision.created_at).toLocaleTimeString([], { timeStyle: "short" })}
                </span>
              </button>
              {selected === revision.number && !isHead && (
                <RevisionDetail
                  project={project}
                  number={revision.number}
                  onRestored={() => setSelected(null)}
                />
              )}
            </li>
          );
        })}
      </ol>
    </section>
  );
}

interface DetailProps {
  project: Project;
  number: number;
  onRestored: () => void;
}

function RevisionDetail({ project, number, onRestored }: DetailProps) {
  // From the present to the past, so the lines say what restoring would do.
  const comparison = useComparison(project.id, project.revision, number);
  const restore = useRestoreRevision(project.id);
  const canEdit = useCanEdit();
  const effects = comparison.data && describeRestore(comparison.data);

  return (
    <div className="revision-detail">
      <ErrorNote error={comparison.error ?? restore.error} />
      {effects?.length === 0 && <p className="muted">Same content as now.</p>}
      {effects && effects.length > 0 && (
        <>
          <p>Restoring this revision would:</p>
          <ul>
            {effects.map((effect) => (
              <li key={effect.key}>{effect.text}</li>
            ))}
          </ul>
          {canEdit && (
            <button
              type="button"
              disabled={restore.isPending}
              onClick={() => restore.mutate(number, { onSuccess: onRestored })}
            >
              Restore revision {number}
            </button>
          )}
        </>
      )}
    </div>
  );
}

export function describeRestore({ project, tracks, segments }: Comparison) {
  const effects: { key: string; text: string }[] = [];
  const add = (key: string, text: string) => effects.push({ key, text });

  if (Object.keys(project).length > 0) add("project", "Change the project details");
  for (const track of tracks.added) add(track.id, `Bring back the track ${track.name}`);
  for (const track of tracks.removed) add(track.id, `Remove the track ${track.name}`);
  for (const { id, fields } of tracks.changed) {
    if (fields.name) add(`${id}-name`, `Rename the track ${fields.name.from} to ${fields.name.to}`);
    if (fields.effects) add(`${id}-effects`, "Change a track's effects");
    if (fields.duck_db) add(`${id}-ducking`, "Change how much a track is lowered under others");
    if (fields.position) add(`${id}-position`, "Move a track");
  }
  for (const segment of segments.added) add(segment.id, `Bring back ${excerpt(segment.text)}`);
  for (const segment of segments.removed) add(segment.id, `Remove ${excerpt(segment.text)}`);
  for (const { id, fields } of segments.changed) {
    if (fields.text)
      add(`${id}-text`, `Change ${excerpt(String(fields.text.from))} to ${excerpt(String(fields.text.to))}`);
    if (fields.speaker_id) add(`${id}-speaker`, "Change a segment's speaker");
    if (fields.asset_id)
      add(`${id}-audio`, fields.asset_id.to ? "Use an earlier take" : "Take the audio off a segment");
    if (fields.effects) add(`${id}-effects`, "Change a segment's effects");
    if (fields.pause_before_ms) add(`${id}-pause`, "Change the pause before a segment");
    if (fields.position || fields.track_id) add(`${id}-position`, "Move a segment");
  }
  return effects;
}
