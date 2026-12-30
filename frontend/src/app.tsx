import { QueryClient, QueryClientProvider } from "@tanstack/react-query";
import { useEffect, useState } from "react";
import { BrowserRouter, Route, Routes } from "react-router";
import { ApiError } from "./api/client.ts";
import { HomePage } from "./pages/home.tsx";
import { ProjectPage } from "./pages/project.tsx";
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

  // Nothing one user loaded may be shown to the next.
  useEffect(() => {
    if (!token) client.clear();
  }, [client, token]);

  return (
    <QueryClientProvider client={client}>
      {token ? (
        <BrowserRouter>
          <Routes>
            <Route path="/projects/:id" element={<ProjectPage />} />
            <Route path="/workspaces/:id/workflows" element={<WorkflowsPage />} />
            <Route path="*" element={<HomePage />} />
          </Routes>
        </BrowserRouter>
      ) : (
        <SignInPage />
      )}
    </QueryClientProvider>
  );
}
