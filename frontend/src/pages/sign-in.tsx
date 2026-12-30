import { useMutation } from "@tanstack/react-query";
import { useState } from "react";
import { verifyToken } from "../api/client.ts";
import { Mark } from "../brand.tsx";
import { ErrorNote } from "../components.tsx";
import { useSession } from "../session.ts";
import { EntryPage } from "./entry.tsx";

export function SignInPage() {
  return (
    <EntryPage>
      <title>Sign in, AudioOS</title>
      <Mark size={32} />
      <h1>AudioOS</h1>
      <p>Write, voice and edit audio projects line by line.</p>
      <SignInForm />
      <p className="muted">
        Use the token you got when you joined. It is forgotten when you close this tab. Whoever runs AudioOS
        can make a new one with <code>bin/rails audioos:issue_token</code>.
      </p>
    </EntryPage>
  );
}

export function SignInForm() {
  const signIn = useSession((session) => session.signIn);
  const [token, setToken] = useState("");
  const verify = useMutation({ mutationFn: verifyToken, onSuccess: (_, verified) => signIn(verified) });

  return (
    <form
      onSubmit={(event) => {
        event.preventDefault();
        verify.mutate(token.trim());
      }}
    >
      <label>
        <span>API token</span>
        <input
          type="password"
          value={token}
          onChange={(event) => setToken(event.target.value)}
          autoComplete="off"
          required
        />
      </label>
      <button type="submit" className="primary" disabled={verify.isPending}>
        Sign in
      </button>
      <ErrorNote error={verify.error} />
    </form>
  );
}
