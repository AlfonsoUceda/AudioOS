import { ChevronLeft, Eye } from "lucide-react";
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
import { Dock } from "../studio/dock.tsx";
import { Inspector } from "../studio/inspector.tsx";
import { layOut } from "../studio/layout.ts";
import { CanEdit } from "../studio/permissions.ts";
import { TrackSection } from "../studio/track-section.tsx";

export function ProjectPage() {
  const { id = "" } = useParams();
  const project = useProject(id);

  if (project.data)
    return (
      <CanEdit value={project.data.can_edit}>
        <Studio key={id} project={project.data} />
      </CanEdit>
    );
  return (
    <main className="page">
      <Link to="/">All projects</Link>
      {project.error ? <ErrorNote error={project.error} /> : <p className="muted">Loading the project…</p>}
    </main>
  );
}

function Studio({ project }: { project: Project }) {
  const speakers = useSpeakers(project.workspace_id).data ?? [];
  const createTrack = useCreateTrack(project.id);
  const generate = useGenerate(project.id);
  const { lanes, durationMs } = layOut(project);
  const outdated = segmentsOf(project).filter(needsAudio).length;

  return (
    <div className="studio">
      <title>{`${project.name}, AudioOS`}</title>
      <header className="studio-bar">
        <Link to={`/workspaces/${project.workspace_id}`} className="back">
          <ChevronLeft size={17} aria-hidden="true" /> Projects
        </Link>
        <h1>{project.name}</h1>
        <span className="muted">Revision {project.revision}</span>
        {!project.can_edit && (
          <span className="badge">
            <Eye size={14} aria-hidden="true" /> View only
          </span>
        )}
        <span className="spacer" />
        <ErrorNote error={generate.error} />
        {project.can_edit && (
          <button
            type="button"
            className="primary"
            disabled={outdated === 0 || generate.isPending}
            onClick={() => generate.mutate(undefined)}
          >
            {outdated === 0 ? "Nothing to generate" : `Generate ${outdated} changed`}
          </button>
        )}
      </header>
      <main className="script">
        <div className="script-inner">
          {project.tracks.length === 0 && (
            <div className="empty">
              <h2>{project.can_edit ? "Start with a track" : "Nothing here yet"}</h2>
              <p>
                {project.can_edit
                  ? "Tracks play together, like a voice and an announcer. Name the first one, then write its lines."
                  : "This project has no tracks yet."}
              </p>
            </div>
          )}
          {project.tracks.map((track, index) => (
            <TrackSection
              key={track.id}
              projectId={project.id}
              workspaceId={project.workspace_id}
              tracks={project.tracks}
              index={index}
              speakers={speakers}
              clips={lanes[index]?.clips ?? []}
            />
          ))}
          {project.can_edit && (
            <NameForm
              label="New track"
              action="Add track"
              placeholder="Such as Voice"
              pending={createTrack.isPending}
              error={createTrack.error}
              onSubmit={createTrack.mutateAsync}
            />
          )}
        </div>
      </main>
      <Inspector project={project} />
      <Dock lanes={lanes} durationMs={durationMs} speakers={speakers} />
    </div>
  );
}
