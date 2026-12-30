import { Link, useNavigate } from "react-router";
import {
  useCreateProject,
  useCreateWorkspace,
  useProjects,
  useUsage,
  useWorkspaces,
} from "../api/queries.ts";
import type { Workspace } from "../api/types.ts";
import { ErrorNote, NameForm } from "../components.tsx";
import { useSession } from "../session.ts";
import { SpendingLimit } from "./spending-limit.tsx";
import { UsageSummary } from "./usage-summary.tsx";

export function HomePage() {
  const workspaces = useWorkspaces();
  const createWorkspace = useCreateWorkspace();
  const signOut = useSession((session) => session.signOut);

  return (
    <>
      <header className="bar">
        <h1>AudioOS</h1>
        <button type="button" className="quiet" onClick={signOut}>
          Sign out
        </button>
      </header>
      <main className="home">
        <ErrorNote error={workspaces.error} />
        {workspaces.data?.length === 0 && (
          <p className="muted">Create a workspace to hold your projects and speakers.</p>
        )}
        {workspaces.data?.map((workspace) => (
          <WorkspaceSection key={workspace.id} workspace={workspace} />
        ))}
        {workspaces.data && (
          <NameForm
            label="New workspace"
            action="Create workspace"
            pending={createWorkspace.isPending}
            error={createWorkspace.error}
            onSubmit={createWorkspace.mutateAsync}
          />
        )}
      </main>
    </>
  );
}

function WorkspaceSection({ workspace }: { workspace: Workspace }) {
  const projects = useProjects(workspace.id);
  const createProject = useCreateProject(workspace.id);
  const usage = useUsage(workspace.id);
  const navigate = useNavigate();

  return (
    <section className="workspace" aria-label={workspace.name}>
      <div className="workspace-head">
        <h2>{workspace.name}</h2>
        {workspace.can_manage && <Link to={`/workspaces/${workspace.id}/people`}>People</Link>}
        {workspace.can_manage && <Link to={`/workspaces/${workspace.id}/apps`}>Apps</Link>}
        <Link to={`/workspaces/${workspace.id}/workflows`}>Workflows</Link>
      </div>
      <ErrorNote error={projects.error} />
      <ul className="project-list">
        {projects.data?.map((project) => (
          <li key={project.id}>
            <Link to={`/projects/${project.id}`}>
              <span>{project.name}</span>
              <span className="muted">
                Revision {project.revision}, {new Date(project.updated_at).toLocaleDateString()}
              </span>
            </Link>
          </li>
        ))}
      </ul>
      <ErrorNote error={usage.error} />
      {usage.data && <UsageSummary rows={usage.data.rows} />}
      {usage.data && (
        <SpendingLimit
          workspaceId={workspace.id}
          spending={usage.data.this_month}
          canManage={workspace.can_manage}
        />
      )}
      {workspace.can_edit && (
        <NameForm
          label="New project"
          action="Create project"
          pending={createProject.isPending}
          error={createProject.error}
          onSubmit={async (name) => {
            const project = await createProject.mutateAsync(name);
            navigate(`/projects/${project.id}`);
          }}
        />
      )}
    </section>
  );
}
