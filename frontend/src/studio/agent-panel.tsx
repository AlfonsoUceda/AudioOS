import { type FormEvent, useState } from "react";
import {
  segmentsOf,
  useAgentModels,
  useAgentSessions,
  useAskAgent,
  useDecideOnPlan,
} from "../api/queries.ts";
import type { AgentSession, Comparison, Project, Speaker } from "../api/types.ts";
import { ErrorNote, excerpt } from "../components.tsx";
import { priceNote } from "../money.ts";
import { useCanEdit } from "./permissions.ts";

const OUTCOMES: Record<AgentSession["status"], string> = {
  planning: "Planning",
  answered: "Answered",
  awaiting_approval: "Waiting for approval",
  applied: "Applied",
  rejected: "Discarded",
  outdated: "Out of date",
  failed: "Failed",
};

export function AgentPanel({ project, speakers }: { project: Project; speakers: Speaker[] }) {
  const sessions = useAgentSessions(project.id);
  const [latest, ...earlier] = sessions.data ?? [];
  const canEdit = useCanEdit();

  return (
    <section aria-label="Assistant" className="agent">
      <h2>Assistant</h2>
      {canEdit && (
        <AskForm
          project={project}
          busy={latest?.status === "planning"}
          suggest={sessions.data !== undefined && !latest}
        />
      )}
      {!canEdit && sessions.data && !latest && (
        <p className="muted">Nobody has asked the assistant for a change yet.</p>
      )}
      <ErrorNote error={sessions.error} />
      {latest && <LatestSession key={latest.id} project={project} session={latest} speakers={speakers} />}
      {earlier.length > 0 && (
        <details>
          <summary className="muted">Earlier requests</summary>
          <ul className="agent-earlier">
            {earlier.map((session) => (
              <li key={session.id}>
                <span>{session.instruction}</span>
                <span className="muted">{outcome(session)}</span>
              </li>
            ))}
          </ul>
        </details>
      )}
    </section>
  );
}

const outcome = ({ status, result_revision_number }: AgentSession) =>
  result_revision_number ? `Revision ${result_revision_number}` : OUTCOMES[status];

/** Requests that every planner understands. */
const SUGGESTIONS = [
  "Generate the changed segments",
  "Add a subtle radio effect to segment 1",
  "Export as MP3",
];

interface AskProps {
  project: Project;
  busy: boolean;
  /** Whether to offer examples. */
  suggest: boolean;
}

function AskForm({ project, busy, suggest }: AskProps) {
  const ask = useAskAgent(project.id);
  const [instruction, setInstruction] = useState("");
  const [focus, setFocus] = useState("");
  const [model, setModel] = useState("");
  const models = useAgentModels();
  const segments = segmentsOf(project);
  // The chosen segment may have been removed since.
  const focusId = segments.some((segment) => segment.id === focus) ? focus : "";

  const submit = (event: FormEvent) => {
    event.preventDefault();
    ask.mutate(
      { instruction, focus_segment_id: focusId || null, model: model || undefined },
      { onSuccess: () => setInstruction("") },
    );
  };

  return (
    <form className="agent-form" onSubmit={submit}>
      <label>
        <span>What should change?</span>
        <textarea
          value={instruction}
          rows={2}
          maxLength={2_000}
          required
          placeholder="Replace “Sunday” with “Monday” and regenerate it"
          onChange={(event) => setInstruction(event.target.value)}
          onKeyDown={(event) => {
            if (event.key === "Enter" && (event.metaKey || event.ctrlKey))
              event.currentTarget.form?.requestSubmit();
          }}
        />
      </label>
      <label>
        <span>“This segment” means</span>
        <select value={focusId} onChange={(event) => setFocus(event.target.value)}>
          <option value="">None chosen</option>
          {segments.map((segment, index) => (
            <option key={segment.id} value={segment.id}>
              {index + 1}. {segment.text.slice(0, 40)}
            </option>
          ))}
        </select>
      </label>
      {models.data && models.data.length > 0 && (
        <label>
          <span>Model</span>
          <select value={model || models.data[0]?.id} onChange={(event) => setModel(event.target.value)}>
            {models.data.map(({ id, name, note }) => (
              <option key={id} value={id}>
                {note ? `${name}, ${note}` : name}
              </option>
            ))}
          </select>
        </label>
      )}
      <button type="submit" className="primary" disabled={busy || ask.isPending || instruction.trim() === ""}>
        Plan the change
      </button>
      <ErrorNote error={ask.error ?? models.error} />
      {suggest && segments.length > 0 && (
        <div className="suggestions">
          <span className="muted">You always see the plan before anything changes. For example:</span>
          {SUGGESTIONS.map((suggestion) => (
            <button key={suggestion} type="button" onClick={() => setInstruction(suggestion)}>
              {suggestion}
            </button>
          ))}
        </div>
      )}
    </form>
  );
}

interface LatestProps {
  project: Project;
  session: AgentSession;
  speakers: Speaker[];
}

function LatestSession({ project, session, speakers }: LatestProps) {
  const decide = useDecideOnPlan(project.id, session.id);
  const model = useAgentModels().data?.find(({ id }) => id === session.planner_version);
  const waiting = session.status === "awaiting_approval";
  const canEdit = useCanEdit();
  const warnings = [...new Set(session.steps.flatMap((step) => step.warning ?? []))];
  const { generations = 0, characters = 0 } = session.estimate;

  return (
    <article className="agent-session" data-status={session.status} aria-live="polite">
      <p className="agent-instruction">{session.instruction}</p>
      <p className="muted">
        <span>{outcome(session)}</span>
        {model && <span>, {model.name}</span>}
      </p>
      {session.reply && <p className="agent-reply">{session.reply}</p>}
      {session.error && <p className="error">{session.error.message}</p>}
      {session.status === "outdated" && <p>The project changed after this plan was made. Ask again.</p>}
      {session.steps.length > 0 && (
        <ol className="agent-steps">
          {session.steps.map((step, index) => (
            // biome-ignore lint/suspicious/noArrayIndexKey: the steps of a plan never change order.
            <li key={index}>{step.summary}</li>
          ))}
        </ol>
      )}
      {session.changes && (
        <ChangeList changes={session.changes} speakers={speakers} emptyNote={session.status === "answered"} />
      )}
      {waiting && generations > 0 && (
        <p>
          Generates {generations} {generations === 1 ? "take" : "takes"}, {characters} characters.{" "}
          {priceNote(session.estimate)}
        </p>
      )}
      {warnings.map((warning) => (
        <p key={warning} className="warning">
          {warning}
        </p>
      ))}
      {waiting && canEdit && (
        <div className="agent-decision">
          <button
            type="button"
            className="primary"
            disabled={decide.isPending}
            onClick={() => decide.mutate("approve")}
          >
            Apply
          </button>
          <button type="button" disabled={decide.isPending} onClick={() => decide.mutate("reject")}>
            Discard
          </button>
        </div>
      )}
      {session.status !== "outdated" && <ErrorNote error={decide.error} />}
    </article>
  );
}

const effectNames = (effects: unknown) =>
  (effects as { type: string }[]).map(({ type }) => type.replaceAll("_", " ")).join(", ") || "none";

interface ChangeListProps {
  changes: Comparison;
  speakers: Speaker[];
  emptyNote: boolean;
}

/** What differs between two versions, with the old and new text one above the other. */
export function ChangeList({ changes, speakers, emptyNote }: ChangeListProps) {
  const { project, tracks, segments } = changes;
  const speaker = (id: unknown) => speakers.find((item) => item.id === id)?.name ?? "No speaker";
  const notes: { key: string; text: string }[] = [];
  const note = (key: string, text: string) => notes.push({ key, text });

  if (Object.keys(project).length > 0) note("project", "Project details change");
  for (const track of tracks.added) note(track.id, `Track ${track.name} is added`);
  for (const track of tracks.removed) note(track.id, `Track ${track.name} is removed`);
  for (const { id, fields } of tracks.changed) {
    if (fields.name) note(id, `Track ${fields.name.from} becomes ${fields.name.to}`);
    if (fields.effects)
      note(
        `${id}-effects`,
        `Track effects: ${effectNames(fields.effects.from)} to ${effectNames(fields.effects.to)}`,
      );
  }
  for (const { id, fields } of segments.changed) {
    if (fields.speaker_id)
      note(
        `${id}-speaker`,
        `Speaker: ${speaker(fields.speaker_id.from)} to ${speaker(fields.speaker_id.to)}`,
      );
    if (fields.asset_id && !fields.text) note(`${id}-audio`, "A segment uses different audio");
    if (fields.effects)
      note(
        `${id}-effects`,
        `Effects: ${effectNames(fields.effects.from)} to ${effectNames(fields.effects.to)}`,
      );
  }
  // Moving one item renumbers its neighbours, so listing each of them would mislead.
  if (segments.changed.some(({ fields }) => fields.position || fields.track_id))
    note("segment-order", "The order of the segments changes");
  if (tracks.changed.some(({ fields }) => fields.position))
    note("track-order", "The order of the tracks changes");
  const texts = [
    ...segments.changed.flatMap(({ id, fields }) =>
      fields.text ? [{ id, from: String(fields.text.from), to: String(fields.text.to) }] : [],
    ),
    ...segments.added.map(({ id, text }) => ({ id, from: null, to: text })),
    ...segments.removed.map(({ id, text }) => ({ id, from: text, to: null })),
  ];

  if (notes.length + texts.length === 0)
    return emptyNote ? <p className="muted">Both revisions have the same content.</p> : null;
  return (
    <ul className="changes" aria-label="Changes">
      {texts.map(({ id, from, to }) => (
        <li key={id}>
          {from !== null && <del>{excerpt(from)}</del>}
          {to !== null && <ins>{excerpt(to)}</ins>}
        </li>
      ))}
      {notes.map(({ key, text }) => (
        <li key={key}>{text}</li>
      ))}
    </ul>
  );
}
