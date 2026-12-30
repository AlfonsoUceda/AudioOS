import { defineConfig } from "@playwright/test";
import { backendEnv } from "./e2e/backend.ts";

const env = { AUDIOOS_API: "http://localhost:3110" };

// Runs the real backend, with its job worker, against a database of its own.
export default defineConfig({
  testDir: "e2e",
  timeout: 60_000,
  use: { actionTimeout: 10_000, baseURL: "http://localhost:5183", viewport: { width: 1360, height: 850 } },
  webServer: [
    {
      command: "bin/rails db:prepare && bin/dev -p 3110",
      cwd: "../backend",
      url: "http://localhost:3110/up",
      env: backendEnv,
      timeout: 60_000,
    },
    { command: "npx vite --port 5183 --strictPort", url: "http://localhost:5183", env },
  ],
});
