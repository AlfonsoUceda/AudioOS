import { expect, test } from "@playwright/test";
import { addMember, issueToken } from "./backend.ts";
import { openTool } from "./tools.ts";

test("a viewer can listen and look, but sees no editing controls", async ({ page, request }) => {
  const stamp = Date.now();
  const owner = { Authorization: `Bearer ${issueToken(`owner-${stamp}@example.com`)}` };
  const post = async (path: string, data: object) => {
    const response = await request.post(`http://localhost:3110/api/v1${path}`, { headers: owner, data });
    expect(response.ok(), await response.text()).toBe(true);
    return (await response.json()).data;
  };
  const workspace = await post("/workspaces", { workspace: { name: "North Studio" } });
  const speaker = await post(`/workspaces/${workspace.id}/speakers`, {
    speaker: { name: "Ana", voices: [{ provider: "mock", voice_id: "mock-alto" }] },
  });
  const project = await post(`/workspaces/${workspace.id}/projects`, { project: { name: "Harbour spot" } });
  const track = await post(`/projects/${project.id}/tracks`, { track: { name: "Voice" } });
  const text = "The harbour opens at six.";
  const segment = await post(`/tracks/${track.id}/segments`, { segment: { text, speaker_id: speaker.id } });
  await post(`/segments/${segment.id}/generations`, {});

  const viewer = `viewer-${stamp}@example.com`;
  const token = issueToken(viewer);
  addMember(viewer, workspace.id, "viewer");
  await page.goto("/");
  await page.getByLabel("API token").fill(token);
  await page.getByRole("button", { name: "Sign in" }).click();
  await expect(page.getByLabel("New project")).toHaveCount(0);
  await page.getByRole("link", { name: /Harbour spot/ }).click();

  await expect(page.getByText("View only")).toBeVisible();
  await expect(page.getByText("Up to date")).toBeVisible({ timeout: 20_000 });
  await expect(page.locator(".segment-text")).toHaveText(text);
  await page.getByRole("button", { name: "Play project" }).click();
  await expect(page.getByRole("button", { name: "Stop" })).toBeVisible();
  await page.getByRole("button", { name: "Takes" }).click();
  await expect(page.getByText("In use")).toBeVisible();
  await openTool(page, "History");
  await page
    .getByRole("region", { name: "History" })
    .getByRole("button", { name: /Segment added/ })
    .click();
  await expect(page.getByText("Restoring this revision would:")).toBeVisible();
  await page.screenshot({ path: "test-results/viewer.png", fullPage: true });

  // The address remembers the open tool, and the arrow keys move between tools.
  await page.reload();
  await expect(page.getByRole("tab", { name: "History" })).toHaveAttribute("aria-selected", "true");
  await page.getByRole("tab", { name: "History" }).press("ArrowLeft");
  await expect(page.getByRole("region", { name: "Export" })).toBeVisible();

  // Nothing left on the page types, chooses or changes anything.
  await expect(page.locator("input, textarea, select")).toHaveCount(0);
  const editing = /^(re)?(generate|remove|add|move|store|use this|apply|discard|export|plan)/i;
  await expect(page.getByRole("button", { name: editing })).toHaveCount(0);
});
