import { useMutation } from "@tanstack/react-query";
import { useState } from "react";
import { verifyToken } from "../api/client.ts";
import { ErrorNote } from "../components.tsx";
import { useSession } from "../session.ts";

export function SignInPage() {
  const signIn = useSession((session) => session.signIn);
  const [token, setToken] = useState("");
  const verify = useMutation({ mutationFn: verifyToken, onSuccess: (_, verified) => signIn(verified) });

  return (
    <main className="sign-in">
      <h1>AudioOS</h1>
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
      <p className="muted">
        Create a token with <code>bin/rails audioos:issue_token</code>. It is forgotten when you close this
        tab.
      </p>
    </main>
  );
}
