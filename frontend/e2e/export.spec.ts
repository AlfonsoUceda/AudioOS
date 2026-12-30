import { execFileSync } from "node:child_process";
import { expect, test } from "@playwright/test";
import { issueToken } from "./backend.ts";

test("shape a segment with effects and export the project", async ({ page, request }) => {
  const token = issueToken(`e2e-export-${Date.now()}@example.com`);
  const create = async (path: string, data: object) => {
    const response = await request.post(`/api/v1${path}`, {
      data,
      headers: { Authorization: `Bearer ${token}` },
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
  for (const text of ["The harbour opens at six.", "Tickets are free on Sunday."])
    await create(`/tracks/${track.id}/segments`, { segment: { text, speaker_id: speaker.id } });

  await page.goto("/");
  await page.getByLabel("API token").fill(token);
  await page.getByRole("button", { name: "Sign in" }).click();
  await page.getByRole("link", { name: /Harbour spot/ }).click();

  const panel = page.getByRole("region", { name: "Export" });
  const start = panel.getByRole("button", { name: /^Export revision/ });
  await expect(panel.getByText("2 segments have no audio yet.")).toBeVisible();
  await expect(start).toBeDisabled();
  await page.getByRole("button", { name: "Generate 2 changed" }).click();
  await expect(page.getByText("Up to date")).toHaveCount(2, { timeout: 20_000 });

  // Doubling the speed halves what is heard, and the original stays one click away.
  const segment = page.getByRole("region", { name: "Voice" }).locator("li.segment").first();
  const seconds = async () => Number((await segment.locator(".duration").innerText()).split(":")[1]);
  await expect(segment.locator(".duration")).toHaveText(/\d/);
  const before = await seconds();
  await segment.getByText("Effects", { exact: true }).click();
  await segment.getByLabel("Add effect").selectOption("speed");
  await segment.getByLabel(/^Factor/).fill("2");
  await expect.poll(seconds, { timeout: 20_000 }).toBeCloseTo(before / 2, 0);
  await expect.poll(seconds).toBeLessThan(before * 0.6);
  await segment.getByLabel("Add effect").selectOption("radio");
  await expect(segment.getByText("Effects: Speed, Radio")).toBeVisible();
  await expect(segment.getByText("Applying effects")).toBeHidden({ timeout: 20_000 });
  await segment.getByLabel("Hear without effects").check();
  await expect.poll(seconds).toBe(before);
  await segment.getByLabel("Hear without effects").uncheck();

  await panel.getByLabel("Format").selectOption("mp3");
  await panel.getByLabel("Loudness").selectOption("-16");
  await start.click();
  const save = panel.getByRole("button", { name: "Download" });
  await expect(save).toBeVisible({ timeout: 20_000 });
  await page.screenshot({ path: "test-results/export.png", fullPage: true });
  const [download] = await Promise.all([page.waitForEvent("download"), save.click()]);
  expect(download.suggestedFilename()).toMatch(/^harbour-spot-r\d+\.mp3$/);
  const codec = execFileSync(
    "ffprobe",
    ["-v", "error", "-show_entries", "stream=codec_name", "-of", "csv=p=0", await download.path()],
    { encoding: "utf8" },
  );
  expect(codec.trim()).toBe("mp3");

  await page.setViewportSize({ width: 390, height: 800 });
  await page.screenshot({ path: "test-results/export-narrow.png", fullPage: true });
  const overflow = await page.evaluate(() => document.documentElement.scrollWidth - window.innerWidth);
  expect(overflow).toBeLessThanOrEqual(0);
});
