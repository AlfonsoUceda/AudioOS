import { useState } from "react";
import { useLocation, useNavigate } from "react-router";
import { useAcceptInvitation, useInvitationOffer } from "../api/queries.ts";
import { CopyField, ErrorNote, NameForm } from "../components.tsx";
import { useSession } from "../session.ts";
import { EntryPage } from "./entry.tsx";
import { ROLES } from "./people.tsx";
import { SignInForm } from "./sign-in.tsx";

/** Where an invitation link leads. The link's token is in the address after "#", which browsers never send. */
export function JoinPage() {
  const invitation = useLocation().hash.slice(1);
  const signedIn = useSession((session) => session.token !== null);
  const signIn = useSession((session) => session.signIn);
  const signOut = useSession((session) => session.signOut);
  const offer = useInvitationOffer(invitation);
  const accept = useAcceptInvitation(invitation);
  const navigate = useNavigate();
  const [newToken, setNewToken] = useState<string | null>(null);
  const open = () => navigate("/", { replace: true });

  if (newToken)
    return (
      <EntryPage>
        <h1>You're in</h1>
        <p>
          This is your token to sign in with. Save it now, for example in a password manager. It works like a
          password and is not shown again.
        </p>
        <CopyField label="Your token" value={newToken} />
        <button
          type="button"
          className="primary"
          onClick={() => {
            signIn(newToken);
            open();
          }}
        >
          I saved it, open the studio
        </button>
      </EntryPage>
    );

  return (
    <EntryPage>
      <title>{offer.data ? `Join ${offer.data.workspace_name}, AudioOS` : "AudioOS"}</title>
      <h1>{offer.data ? `Join ${offer.data.workspace_name}` : "AudioOS"}</h1>
      <ErrorNote error={offer.error} />
      {offer.data && (
        <>
          <p>
            {offer.data.invited_by} invited {offer.data.email}. {ROLES[offer.data.role].about}
          </p>
          {signedIn ? (
            <>
              <button
                type="button"
                className="primary"
                disabled={accept.isPending}
                onClick={() => accept.mutate(null, { onSuccess: open })}
              >
                Join
              </button>
              <button type="button" className="quiet" onClick={signOut}>
                Use another account
              </button>
              <ErrorNote error={accept.error} />
            </>
          ) : offer.data.has_account ? (
            <>
              <p>You already have an account. Sign in to join.</p>
              <SignInForm />
            </>
          ) : (
            <NameForm
              label="Your name"
              action="Join"
              primary
              pending={accept.isPending}
              error={accept.error}
              onSubmit={async (name) => setNewToken((await accept.mutateAsync(name)).token)}
            />
          )}
        </>
      )}
    </EntryPage>
  );
}
