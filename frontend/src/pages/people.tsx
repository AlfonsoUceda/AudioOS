import { type FormEvent, useState } from "react";
import { useParams } from "react-router";
import {
  useCancelInvitation,
  useChangeRole,
  useInvitations,
  useInvite,
  useMembers,
  useRemoveMember,
  useWorkspaces,
} from "../api/queries.ts";
import type { AssignableRole, Member } from "../api/types.ts";
import { CopyField, ErrorNote } from "../components.tsx";

export const ROLES: Record<AssignableRole, { label: string; about: string }> = {
  editor: { label: "Can edit", about: "You can edit projects and generate audio." },
  viewer: { label: "Can view", about: "You can listen, compare versions and download exports." },
};

export function PeoplePage() {
  const { id = "" } = useParams();
  const workspace = useWorkspaces().data?.find((item) => item.id === id);
  const members = useMembers(id);
  const invitations = useInvitations(id);
  const cancel = useCancelInvitation(id);

  return (
    <>
      <title>{workspace ? `People in ${workspace.name}, AudioOS` : "AudioOS"}</title>
      <header className="page-head">
        <h1>{workspace ? `People in ${workspace.name}` : "People"}</h1>
        <p>
          Editors change projects and generate audio. Viewers listen, compare versions and download exports.
        </p>
      </header>
      <ErrorNote error={members.error ?? invitations.error ?? cancel.error} />
      <ul className="people rows" aria-label="Members">
        {members.data?.map((member) => (
          <MemberRow key={member.id} workspaceId={id} member={member} />
        ))}
      </ul>
      {members.data && <InviteForm workspaceId={id} />}
      {invitations.data && invitations.data.length > 0 && (
        <section aria-label="Waiting to join">
          <h2>Waiting to join</h2>
          <ul className="people rows">
            {invitations.data.map((invitation) => (
              <li key={invitation.id}>
                <span>{invitation.email}</span>
                <span className="muted">
                  {ROLES[invitation.role].label},{" "}
                  {new Date(invitation.expires_at) < new Date() ? "link expired" : "link works until"}{" "}
                  {new Date(invitation.expires_at).toLocaleDateString()}
                </span>
                <button
                  type="button"
                  className="quiet"
                  disabled={cancel.isPending}
                  onClick={() => cancel.mutate(invitation.id)}
                >
                  Cancel
                </button>
              </li>
            ))}
          </ul>
        </section>
      )}
    </>
  );
}

function MemberRow({ workspaceId, member }: { workspaceId: string; member: Member }) {
  const change = useChangeRole(workspaceId);
  const remove = useRemoveMember(workspaceId);

  return (
    <li>
      <span className="person">
        <strong>{member.name}</strong> <span className="muted">{member.email}</span>
      </span>
      {member.role === "owner" ? (
        <span className="muted">Owner</span>
      ) : (
        <>
          <RoleSelect
            label={`Role of ${member.name}`}
            value={member.role}
            onChange={(role) => change.mutate({ id: member.id, role })}
          />
          <button
            type="button"
            className="quiet"
            aria-label={`Remove ${member.name}`}
            disabled={remove.isPending}
            onClick={() => remove.mutate(member.id)}
          >
            Remove
          </button>
        </>
      )}
      <ErrorNote error={change.error ?? remove.error} />
    </li>
  );
}

function InviteForm({ workspaceId }: { workspaceId: string }) {
  const invite = useInvite(workspaceId);
  const [email, setEmail] = useState("");
  const [role, setRole] = useState<AssignableRole>("editor");

  const submit = (event: FormEvent) => {
    event.preventDefault();
    invite.mutate({ email, role }, { onSuccess: () => setEmail("") });
  };

  return (
    <section className="panel" aria-label="Invite someone">
      <h2>Invite someone</h2>
      <form onSubmit={submit}>
        <label>
          <span>Email</span>
          <input
            type="email"
            value={email}
            onChange={(event) => setEmail(event.target.value)}
            maxLength={254}
            required
          />
        </label>
        <RoleSelect label="Role" value={role} onChange={setRole} />
        <button type="submit" className="primary" disabled={invite.isPending}>
          Create link
        </button>
      </form>
      <ErrorNote error={invite.error} />
      {invite.data && (
        <>
          <CopyField
            label={`Link for ${invite.data.email}`}
            value={`${window.location.origin}/join#${invite.data.token}`}
          />
          <p className="muted">
            AudioOS sends no email, so send this link yourself. It works once, for 7 days, and is not shown
            again. Whoever opens it first joins, so send it only to that person.
          </p>
        </>
      )}
    </section>
  );
}

interface RoleSelectProps {
  label: string;
  value: AssignableRole;
  onChange: (role: AssignableRole) => void;
}

function RoleSelect({ label, value, onChange }: RoleSelectProps) {
  return (
    <select
      aria-label={label}
      value={value}
      onChange={(event) => onChange(event.target.value as AssignableRole)}
    >
      {Object.entries(ROLES).map(([role, { label: text }]) => (
        <option key={role} value={role}>
          {text}
        </option>
      ))}
    </select>
  );
}
