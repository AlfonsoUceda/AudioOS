import { expect, test } from "@playwright/test";
import { issueToken } from "./backend.ts";
import { openTool } from "./tools.ts";

test("build a workflow, run it, approve each stop and download the file", async ({ page, request }) => {
  const token = issueToken(`workflow-${Date.now()}@example.com`);
  const create = async (path: string, data: unknown) => {
    const response = await request.post(`/api/v1${path}`, {
      headers: { Authorization: `Bearer ${token}` },
      data,
    });
    expect(response.ok()).toBe(true);
    return (await response.json()).data;
  };
  const workspace = await create("/workspaces", { workspace: { name: "North Studio" } });
  const speaker = await create(`/workspaces/${workspace.id}/speakers`, {
    speaker: { name: "Ana", voices: [{ provider: "mock", voice_id: "mock-alto" }] },
  });
  const project = await create(`/workspaces/${workspace.id}/projects`, { project: { name: "Harbour spot" } });
  const track = await create(`/projects/${project.id}/tracks`, { track: { name: "Voice" } });
  for (const text of ["The harbour opens on Sunday.", "Bring a coat."])
    await create(`/tracks/${track.id}/segments`, { segment: { text, speaker_id: speaker.id } });

  await page.goto("/");
  await page.getByLabel("API token").fill(token);
  await page.getByRole("button", { name: "Sign in" }).click();
  await page.getByRole("link", { name: "Workflows" }).click();

  await page.getByRole("button", { name: "New workflow" }).click();
  await page.getByLabel("Name", { exact: true }).fill("Deliver radio spot");
  await page.getByLabel("Add step").selectOption("Apply effects");
  const effects = page.getByRole("listitem", { name: "Step 4" });
  await effects.getByLabel("Add effect").selectOption("Radio");
  for (const step of [4, 3, 2])
    await page
      .getByRole("listitem", { name: `Step ${step}` })
      .getByLabel("Move up")
      .click();
  await page.getByRole("listitem", { name: "Step 1" }).getByLabel("Only the track named").fill("Voice");
  await page.getByRole("listitem", { name: "Step 4" }).getByLabel("Format").selectOption("MP3");
  await page.screenshot({ path: "test-results/workflow-editor.png", fullPage: true });
  await page.getByRole("button", { name: "Save workflow" }).click();
  await expect(page.getByText("Apply effects, Generate speech, Ask for a review, Export")).toBeVisible();

  await page.getByRole("link", { name: "Projects" }).click();
  await page.getByRole("link", { name: /Harbour spot/ }).click();
  await openTool(page, "Workflows");
  const panel = page.getByRole("region", { name: "Workflows" });
  await panel.getByRole("button", { name: "Run on this project" }).click();
  await expect(
    panel.getByText(/Generate audio for 2 segments \(41 characters\)\. This is free\./),
  ).toBeVisible({
    timeout: 15_000,
  });
  await expect(page.getByText("Effects: Radio")).toHaveCount(2);
  await page.screenshot({ path: "test-results/workflow-approval.png", fullPage: true });

  await panel.getByRole("button", { name: "Approve" }).click();
  await expect(panel.getByText("Listen to the project before it is exported")).toBeVisible({
    timeout: 20_000,
  });
  await expect(page.getByText("Up to date")).toHaveCount(2);
  await panel.getByRole("button", { name: "Approve" }).click();
  await expect(panel.getByText("Finished")).toBeVisible({ timeout: 20_000 });

  const download = page.waitForEvent("download");
  await panel.getByRole("button", { name: "Download" }).click();
  expect((await download).suggestedFilename()).toMatch(/\.mp3$/);
});
