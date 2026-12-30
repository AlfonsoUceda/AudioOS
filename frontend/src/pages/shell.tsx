import { AudioLines, Blocks, LogOut, Plus, Users, Workflow } from "lucide-react";
import { useState } from "react";
import { Link, NavLink, Outlet, useNavigate, useParams } from "react-router";
import { useCreateWorkspace, usePendingApprovals, useWorkspaces } from "../api/queries.ts";
import { Mark } from "../brand.tsx";
import { Dialog, ErrorNote, NameForm } from "../components.tsx";
import { useSession } from "../session.ts";

/** The frame around every page of a workspace. */
export function Shell() {
  const { id = "" } = useParams();
  const workspaces = useWorkspaces();
  const approvals = usePendingApprovals(id);
  const signOut = useSession((session) => session.signOut);
  const navigate = useNavigate();
  const [creating, setCreating] = useState(false);
  const workspace = workspaces.data?.find((item) => item.id === id);
  const home = `/workspaces/${id}`;
  const waiting = approvals.data?.length ?? 0;

  return (
    <div className="shell">
      <div className="shell-nav">
        <Link to="/" className="wordmark" translate="no">
          <Mark /> AudioOS
        </Link>
        {workspaces.data && workspaces.data.length > 1 ? (
          <select
            aria-label="Workspace"
            value={workspace ? id : ""}
            onChange={(event) => navigate(`/workspaces/${event.target.value}`)}
          >
            {!workspace && <option value="">Choose a workspace</option>}
            {workspaces.data.map(({ id: value, name }) => (
              <option key={value} value={value}>
                {name}
              </option>
            ))}
          </select>
        ) : (
          <p className="shell-workspace">{workspace?.name}</p>
        )}
        <nav className="shell-links" aria-label="Workspace pages">
          <NavLink to={home} end>
            <AudioLines size={17} aria-hidden="true" /> Projects
          </NavLink>
          <NavLink to={`${home}/workflows`}>
            <Workflow size={17} aria-hidden="true" /> Workflows
            {waiting > 0 && (
              <span className="count" title="Waiting for approval">
                {waiting}
              </span>
            )}
          </NavLink>
          {workspace?.can_manage && (
            <>
              <NavLink to={`${home}/people`}>
                <Users size={17} aria-hidden="true" /> People
              </NavLink>
              <NavLink to={`${home}/apps`}>
                <Blocks size={17} aria-hidden="true" /> Apps
              </NavLink>
            </>
          )}
        </nav>
        <div className="shell-foot">
          <button type="button" className="quiet" onClick={() => setCreating(true)}>
            <Plus size={17} aria-hidden="true" /> New workspace
          </button>
          <button type="button" className="quiet" onClick={signOut}>
            <LogOut size={17} aria-hidden="true" /> Sign out
          </button>
        </div>
      </div>
      <main className="page">
        <ErrorNote error={workspaces.error} />
        <Outlet />
      </main>
      {creating && (
        <Dialog title="New workspace" onClose={() => setCreating(false)}>
          <NewWorkspace onCreated={() => setCreating(false)} />
        </Dialog>
      )}
    </div>
  );
}

export function NewWorkspace({ onCreated }: { onCreated?: () => void }) {
  const create = useCreateWorkspace();
  const navigate = useNavigate();
  return (
    <NameForm
      label="New workspace"
      action="Create workspace"
      placeholder="Your studio, or a client"
      primary
      pending={create.isPending}
      error={create.error}
      onSubmit={async (name) => {
        const workspace = await create.mutateAsync(name);
        onCreated?.();
        navigate(`/workspaces/${workspace.id}`);
      }}
    />
  );
}
