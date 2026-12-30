import { ChevronRight } from "lucide-react";
import { useState } from "react";
import { Link, Navigate, useNavigate, useParams } from "react-router";
import { ago } from "../ago.ts";
import {
  useCreateProject,
  usePendingApprovals,
  useProjects,
  useUsage,
  useWorkspaces,
} from "../api/queries.ts";
import type { ProjectSummary, Workspace } from "../api/types.ts";
import { ErrorNote, NameForm } from "../components.tsx";
import { useSession } from "../session.ts";
import { EntryPage } from "./entry.tsx";
import { NewWorkspace } from "./shell.tsx";
import { SpendingLimit } from "./spending-limit.tsx";
import { UsageSummary } from "./usage-summary.tsx";

/** Opens the first workspace, or helps to create it. */
export function HomePage() {
  const workspaces = useWorkspaces();
  const signOut = useSession((session) => session.signOut);
  const first = workspaces.data?.[0];
  if (first) return <Navigate to={`/workspaces/${first.id}`} replace />;

  return (
    <EntryPage>
      <title>AudioOS</title>
      <h1>{workspaces.data ? "Create your first workspace" : "AudioOS"}</h1>
      <ErrorNote error={workspaces.error} />
      {workspaces.data && (
        <>
          <p>A workspace holds the projects, speakers and people of one studio or client.</p>
          <NewWorkspace />
        </>
      )}
      {workspaces.isPending && <p className="muted">Loading your workspaces…</p>}
      <div>
        <button type="button" onClick={signOut}>
          Sign out
        </button>
      </div>
    </EntryPage>
  );
}

export function WorkspacePage() {
  const { id = "" } = useParams();
  const workspaces = useWorkspaces();
  const workspace = workspaces.data?.find((item) => item.id === id);

  if (workspace) return <Projects key={id} workspace={workspace} />;
  if (!workspaces.data) return null;
  return (
    <div className="empty">
      <h1>This workspace is not available</h1>
      <p>It may have been removed, or you may no longer be a member.</p>
      <Link to="/">Open another workspace</Link>
    </div>
  );
}

const SEARCH_FROM = 7;

function Projects({ workspace }: { workspace: Workspace }) {
  const projects = useProjects(workspace.id);
  const createProject = useCreateProject(workspace.id);
  const usage = useUsage(workspace.id);
  const navigate = useNavigate();
  const [search, setSearch] = useState("");
  const all = projects.data ?? [];
  const wanted = search.trim().toLowerCase();
  const found = all.filter(({ name }) => name.toLowerCase().includes(wanted));

  return (
    <section className="workspace" aria-label={workspace.name}>
      <title>{`Projects in ${workspace.name}, AudioOS`}</title>
      <header className="list-head">
        <h1>Projects</h1>
        {all.length >= SEARCH_FROM && (
          <input
            type="search"
            aria-label="Find a project"
            placeholder="Find a project"
            value={search}
            onChange={(event) => setSearch(event.target.value)}
          />
        )}
      </header>
      {workspace.can_edit && (
        <div className="new-project">
          <NameForm
            label="New project"
            action="Create project"
            placeholder="Spring campaign, radio spot"
            primary
            pending={createProject.isPending}
            error={createProject.error}
            onSubmit={async (name) => {
              const project = await createProject.mutateAsync(name);
              navigate(`/projects/${project.id}`);
            }}
          />
        </div>
      )}
      <PendingApprovals workspaceId={workspace.id} projects={all} />
      <ErrorNote error={projects.error} />
      {projects.data?.length === 0 && (
        <div className="empty">
          <h2>No projects yet</h2>
          <p>
            {workspace.can_edit
              ? "A project holds a script, its speakers and every version of its audio. Name the first one above."
              : "Projects appear here when an editor creates one."}
          </p>
        </div>
      )}
      {all.length > 0 && found.length === 0 && (
        <p className="muted">No project has “{search}” in its name.</p>
      )}
      {found.length > 0 && (
        <ul className="project-list rows" aria-label="Projects">
          {found.map((project) => (
            <li key={project.id}>
              <Link to={`/projects/${project.id}`}>
                <span>{project.name}</span>
                <span className="muted revision-count">Revision {project.revision}</span>
                <time
                  className="muted"
                  dateTime={project.updated_at}
                  title={new Date(project.updated_at).toLocaleString()}
                >
                  {ago(project.updated_at)}
                </time>
                <ChevronRight size={16} aria-hidden="true" />
              </Link>
            </li>
          ))}
        </ul>
      )}
      <ErrorNote error={usage.error} />
      {usage.data && (
        <div className="panel">
          <h2>Spending</h2>
          {usage.data.rows.length === 0 && <p className="muted">Nothing generated this month.</p>}
          <UsageSummary rows={usage.data.rows} />
          <SpendingLimit
            workspaceId={workspace.id}
            spending={usage.data.this_month}
            canManage={workspace.can_manage}
          />
        </div>
      )}
    </section>
  );
}

/** Workflows that stopped until a person decides. */
export function PendingApprovals({
  workspaceId,
  projects,
}: {
  workspaceId: string;
  projects: ProjectSummary[];
}) {
  const approvals = usePendingApprovals(workspaceId);
  if (!approvals.data?.length) return <ErrorNote error={approvals.error} />;

  return (
    <section className="stack" aria-label="Waiting for approval">
      <h2>Waiting for approval</h2>
      <ul className="project-list approvals rows">
        {approvals.data.map(({ id, project_id, message }) => (
          <li key={id}>
            <Link to={`/projects/${project_id}?tool=workflows`}>
              <span>{projects.find((project) => project.id === project_id)?.name ?? "Project"}</span>
              <span className="muted">{message}</span>
              <ChevronRight size={16} aria-hidden="true" />
            </Link>
          </li>
        ))}
      </ul>
    </section>
  );
}
