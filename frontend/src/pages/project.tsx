import { Link, useParams } from "react-router";
import {
  needsAudio,
  segmentsOf,
  useCreateTrack,
  useGenerate,
  useProject,
  useSpeakers,
} from "../api/queries.ts";
import type { Project } from "../api/types.ts";
import { ErrorNote, NameForm } from "../components.tsx";
import { AgentPanel } from "../studio/agent-panel.tsx";
import { HistoryPanel } from "../studio/history-panel.tsx";
import { usePlayer } from "../studio/player.ts";
import { SpeakersPanel } from "../studio/speakers-panel.tsx";
import { TrackSection } from "../studio/track-section.tsx";

export function ProjectPage() {
  const { id = "" } = useParams();
  const project = useProject(id);

  if (project.data) return <Studio project={project.data} />;
  return (
    <main className="home">
      <Link to="/">All projects</Link>
      {project.error ? <ErrorNote error={project.error} /> : <p className="muted">Loading the project</p>}
    </main>
  );
}

function Studio({ project }: { project: Project }) {
  const speakers = useSpeakers(project.workspace_id);
  const createTrack = useCreateTrack(project.id);
  const generate = useGenerate(project.id);
  const segments = segmentsOf(project);
  const outdated = segments.filter(needsAudio).length;

  return (
    <div className="studio">
      <header className="bar">
        <Link to="/" className="muted">
          Projects
        </Link>
        <h1>{project.name}</h1>
        <span className="muted">Revision {project.revision}</span>
        <ErrorNote error={generate.error} />
        <span className="spacer" />
        <PlayAll segmentIds={segments.filter((segment) => segment.asset_id).map((segment) => segment.id)} />
        <button
          type="button"
          className="primary"
          disabled={outdated === 0 || generate.isPending}
          onClick={() => generate.mutate(undefined)}
        >
          {outdated === 0 ? "Nothing to generate" : `Generate ${outdated} changed`}
        </button>
      </header>
      <main className="tracks">
        {project.tracks.length === 0 && (
          <p className="muted">Add a track, such as “Voice”, to start writing segments.</p>
        )}
        {project.tracks.map((track) => (
          <TrackSection key={track.id} projectId={project.id} track={track} speakers={speakers.data ?? []} />
        ))}
        <NameForm
          label="New track"
          action="Add track"
          pending={createTrack.isPending}
          error={createTrack.error}
          onSubmit={createTrack.mutateAsync}
        />
      </main>
      <aside className="side">
        <ErrorNote error={speakers.error} />
        <AgentPanel project={project} speakers={speakers.data ?? []} />
        <SpeakersPanel workspaceId={project.workspace_id} speakers={speakers.data ?? []} />
        <HistoryPanel project={project} />
      </aside>
    </div>
  );
}

function PlayAll({ segmentIds }: { segmentIds: string[] }) {
  const { playing, play, stop } = usePlayer();
  return (
    <button
      type="button"
      disabled={segmentIds.length === 0}
      onClick={() => (playing ? stop() : play(segmentIds))}
    >
      {playing ? "Stop" : "Play all"}
    </button>
  );
}
