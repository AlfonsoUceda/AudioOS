import { type FormEvent, useState } from "react";
import { Link, useParams } from "react-router";
import { useApiKeys, useCreateApiKey, useRevokeApiKey, useWorkspaces } from "../api/queries.ts";
import type { ApiKey, AssignableRole } from "../api/types.ts";
import { CopyField, ErrorNote } from "../components.tsx";

const ACCESS: Record<AssignableRole, string> = { editor: "Can edit", viewer: "Can only read" };

const day = (time: string) => new Date(time).toLocaleDateString();

/** What other applications may do with a workspace. Only its owner sees it. */
export function AppsPage() {
  const { id = "" } = useParams();
  const workspace = useWorkspaces().data?.find((item) => item.id === id);
  const keys = useApiKeys(id);

  return (
    <>
      <header className="bar">
        <Link to="/" className="muted">
          Projects
        </Link>
        <h1>{workspace ? `Apps for ${workspace.name}` : "Apps"}</h1>
      </header>
      <main className="home">
        <section className="invite" aria-label="API keys">
          <h2>API keys</h2>
          <p className="muted">
            A key lets another app work in this workspace for you. It cannot manage people, limits or keys,
            and it cannot approve anything.
          </p>
          <ErrorNote error={keys.error} />
          {keys.data && keys.data.length > 0 && (
            <ul className="people" aria-label="Keys">
              {keys.data.map((key) => (
                <KeyRow key={key.id} workspaceId={id} apiKey={key} />
              ))}
            </ul>
          )}
          {keys.data && <NewKey workspaceId={id} />}
        </section>
      </main>
    </>
  );
}

function KeyRow({ workspaceId, apiKey }: { workspaceId: string; apiKey: ApiKey }) {
  const revoke = useRevokeApiKey(workspaceId);
  const [confirming, setConfirming] = useState(false);
  const facts = [
    ACCESS[apiKey.role],
    apiKey.last_used_at ? `last used ${day(apiKey.last_used_at)}` : "never used",
    apiKey.expires_at && `works until ${day(apiKey.expires_at)}`,
  ];

  return (
    <li>
      <span>{apiKey.name}</span>
      <span className="muted">{facts.filter(Boolean).join(", ")}</span>
      {confirming ? (
        <>
          <button type="button" disabled={revoke.isPending} onClick={() => revoke.mutate(apiKey.id)}>
            Revoke {apiKey.name}
          </button>
          <button type="button" className="quiet" onClick={() => setConfirming(false)}>
            Keep it
          </button>
        </>
      ) : (
        <button
          type="button"
          className="quiet"
          aria-label={`Revoke ${apiKey.name}`}
          onClick={() => setConfirming(true)}
        >
          Revoke
        </button>
      )}
      <ErrorNote error={revoke.error} />
    </li>
  );
}

function NewKey({ workspaceId }: { workspaceId: string }) {
  const create = useCreateApiKey(workspaceId);
  const [name, setName] = useState("");
  const [role, setRole] = useState<AssignableRole>("editor");
  const [expiresOn, setExpiresOn] = useState("");

  const submit = (event: FormEvent) => {
    event.preventDefault();
    create.mutate({ name, role, expires_on: expiresOn || null }, { onSuccess: () => setName("") });
  };

  return (
    <>
      <form onSubmit={submit}>
        <label>
          <span>App name</span>
          <input value={name} onChange={(event) => setName(event.target.value)} maxLength={200} required />
        </label>
        <label>
          <span>Access</span>
          <select value={role} onChange={(event) => setRole(event.target.value as AssignableRole)}>
            {Object.entries(ACCESS).map(([value, text]) => (
              <option key={value} value={value}>
                {text}
              </option>
            ))}
          </select>
        </label>
        <label>
          <span>Last day (optional)</span>
          <input type="date" value={expiresOn} onChange={(event) => setExpiresOn(event.target.value)} />
        </label>
        <button type="submit" disabled={create.isPending}>
          Create key
        </button>
      </form>
      <ErrorNote error={create.error} />
      {create.data && (
        <>
          <CopyField label={`Key for ${create.data.name}`} value={create.data.token} />
          <p className="muted">
            Copy it now, because it is not shown again. Keep it on a server, never in a web page: whoever has
            it can use this workspace.
          </p>
        </>
      )}
    </>
  );
}
