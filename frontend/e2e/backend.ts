import { execFileSync } from "node:child_process";

export const backendEnv = {
  RAILS_ENV: "development",
  DATABASE_URL: process.env.E2E_DATABASE_URL ?? "postgres://audioos:audioos@localhost:5432/audioos_e2e",
};

export const issueToken = (email: string) =>
  execFileSync("bin/rails", ["audioos:issue_token"], {
    cwd: "../backend",
    env: { ...process.env, ...backendEnv, EMAIL: email },
    encoding: "utf8",
  }).trim();

export const addMember = (email: string, workspaceId: string, role: string) =>
  execFileSync("bin/rails", ["audioos:add_member"], {
    cwd: "../backend",
    env: { ...process.env, ...backendEnv, EMAIL: email, WORKSPACE_ID: workspaceId, ROLE: role },
  });
