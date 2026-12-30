import { expect, test } from "@playwright/test";
import { issueToken } from "./backend.ts";
import { openTool } from "./tools.ts";

test("ask for a change, review the plan, apply it and compare versions", async ({ page, request }) => {
  const token = issueToken(`agent-${Date.now()}@example.com`);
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
  await page.getByRole("link", { name: /Harbour spot/ }).click();

  const assistant = page.getByRole("region", { name: "Assistant" });
  const texts = page.getByLabel("Segment text", { exact: true });
  const ask = async (instruction: string) => {
    await assistant.getByLabel("What should change?").fill(instruction);
    await assistant.getByRole("button", { name: "Plan the change" }).click();
  };

  await ask(
    'Replace "Sunday" with "Monday", add "See you there." as Ana, add a subtle radio effect to segment 2 and regenerate segment 1',
  );
  await expect(assistant.getByText("“The harbour opens on Monday.”")).toBeVisible({ timeout: 15_000 });
  await expect(assistant.getByText("Effects: none to radio")).toBeVisible();
  await expect(texts).toHaveCount(2);
  await expect(texts.first()).toHaveValue("The harbour opens on Sunday.");
  await page.screenshot({ path: "test-results/agent-plan.png", fullPage: true });

  await assistant.getByRole("button", { name: "Apply" }).click();
  await expect(texts).toHaveCount(3);
  await expect(texts.first()).toHaveValue("The harbour opens on Monday.");
  await expect(page.getByText("Up to date")).toHaveCount(1, { timeout: 20_000 });
  await openTool(page, "History");
  await expect(
    page.getByRole("region", { name: "History" }).getByText("Edited by the assistant"),
  ).toBeVisible();

  await openTool(page, "Assistant");
  await ask("Compare revisions 4 and 5");
  await expect(assistant.getByText("Answered")).toBeVisible({ timeout: 15_000 });
  await expect(assistant.getByRole("list", { name: "Changes" })).toContainText("See you there.");

  await ask("Make segment 1 sound happier");
  await expect(assistant.getByText(/I did not understand/)).toBeVisible({ timeout: 15_000 });
  await page.screenshot({ path: "test-results/agent-reply.png", fullPage: true });

  await ask("Generate the changed segments");
  await expect(assistant.getByText(/Generates 2 takes/)).toBeVisible({ timeout: 15_000 });
  await assistant.getByRole("button", { name: "Apply" }).click();
  await expect(page.getByText("Up to date")).toHaveCount(3, { timeout: 20_000 });

  await ask("Export as MP3");
  await expect(assistant.getByText("Export the project as MP3")).toBeVisible({ timeout: 15_000 });
  await assistant.getByRole("button", { name: "Apply" }).click();
  await openTool(page, "Export");
  await expect(
    page.getByRole("list", { name: "Exports" }).getByRole("button", { name: "Download" }),
  ).toBeVisible({
    timeout: 20_000,
  });
});
