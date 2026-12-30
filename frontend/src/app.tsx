import { QueryClient, QueryClientProvider } from "@tanstack/react-query";
import { useEffect, useState } from "react";
import { BrowserRouter, Route, Routes } from "react-router";
import { ApiError } from "./api/client.ts";
import { AppsPage } from "./pages/apps.tsx";
import { HomePage, WorkspacePage } from "./pages/home.tsx";
import { JoinPage } from "./pages/join.tsx";
import { PeoplePage } from "./pages/people.tsx";
import { ProjectPage } from "./pages/project.tsx";
import { Shell } from "./pages/shell.tsx";
import { SignInPage } from "./pages/sign-in.tsx";
import { WorkflowsPage } from "./pages/workflows.tsx";
import { useSession } from "./session.ts";

const createQueryClient = () =>
  new QueryClient({
    defaultOptions: {
      queries: {
        // Repeating a refused request will not help; a network or server failure might pass.
        retry: (failures, error) =>
          failures < 2 && !(error instanceof ApiError && error.status >= 400 && error.status < 500),
      },
    },
  });

export function App() {
  const [client] = useState(createQueryClient);
  const token = useSession((session) => session.token);

  // Nothing one user loaded may be shown to the next. An invitation belongs to its link instead.
  useEffect(() => {
    if (token) return;
    client.removeQueries({ predicate: ({ queryKey }) => queryKey[0] !== "invitation" });
    client.getMutationCache().clear();
  }, [client, token]);

  return (
    <QueryClientProvider client={client}>
      <BrowserRouter>
        <Routes>
          <Route path="/join" element={<JoinPage />} />
          {token ? (
            <>
              <Route path="/projects/:id" element={<ProjectPage />} />
              <Route path="/workspaces/:id" element={<Shell />}>
                <Route index element={<WorkspacePage />} />
                <Route path="workflows" element={<WorkflowsPage />} />
                <Route path="apps" element={<AppsPage />} />
                <Route path="people" element={<PeoplePage />} />
              </Route>
              <Route path="*" element={<HomePage />} />
            </>
          ) : (
            <Route path="*" element={<SignInPage />} />
          )}
        </Routes>
      </BrowserRouter>
    </QueryClientProvider>
  );
}
