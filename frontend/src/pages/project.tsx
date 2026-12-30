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
import { ExportPanel } from "../studio/export-panel.tsx";
import { HistoryPanel } from "../studio/history-panel.tsx";
import { layOut } from "../studio/layout.ts";
import { usePlayer } from "../studio/player.ts";
import { SpeakersPanel } from "../studio/speakers-panel.tsx";
import { Timeline } from "../studio/timeline.tsx";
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
  const { lanes, durationMs } = layOut(project);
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
        <PlayProject disabled={durationMs === 0} />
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
        <Timeline lanes={lanes} durationMs={durationMs} />
        {project.tracks.map((track, index) => (
          <TrackSection
            key={track.id}
            projectId={project.id}
            tracks={project.tracks}
            index={index}
            speakers={speakers.data ?? []}
          />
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
        <ExportPanel project={project} />
        <HistoryPanel project={project} />
      </aside>
    </div>
  );
}

function PlayProject({ disabled }: { disabled: boolean }) {
  const playing = usePlayer((player) => player.source?.kind === "project");
  const { playProject, stop } = usePlayer.getState();
  return (
    <button type="button" disabled={disabled} onClick={() => (playing ? stop() : playProject())}>
      {playing ? "Stop" : "Play project"}
    </button>
  );
}
