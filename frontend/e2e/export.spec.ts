import { execFileSync } from "node:child_process";
import { readFileSync } from "node:fs";
import { expect, test } from "@playwright/test";
import { issueToken } from "./backend.ts";
import { openTool } from "./tools.ts";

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

  await openTool(page, "Export");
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

  // Effects on the track are heard on every segment, also those without effects of their own.
  const voice = page.getByRole("region", { name: "Voice" });
  const second = voice.locator("li.segment").nth(1);
  const secondSeconds = async () => Number((await second.locator(".duration").innerText()).split(":")[1]);
  const secondBefore = await secondSeconds();
  await voice.getByText("Track effects", { exact: true }).click();
  const trackEffects = voice.getByLabel("Add effect").first();
  await expect(trackEffects.locator("option", { hasText: "Fade" })).toHaveCount(0);
  await trackEffects.selectOption("speed");
  await voice
    .locator(".effects")
    .first()
    .getByLabel(/^Factor/)
    .fill("0.5");
  await expect.poll(secondSeconds, { timeout: 20_000 }).toBeGreaterThan(secondBefore * 1.6);
  await expect(second.getByLabel("Hear without effects")).toBeVisible();
  await expect(voice.getByText("Track effects: Speed")).toBeVisible();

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

  const [subtitles] = await Promise.all([
    page.waitForEvent("download"),
    panel.getByRole("button", { name: "Subtitles" }).click(),
  ]);
  expect(subtitles.suggestedFilename()).toMatch(/^harbour-spot-r\d+\.srt$/);
  expect(readFileSync(await subtitles.path(), "utf8")).toMatch(
    /^1\n00:00:00,000 --> [\d:,]+\nThe harbour opens at six\.\n\n2\n[^\n]+\nTickets are free on Sunday\.\n$/,
  );

  await panel.getByLabel("Files").selectOption("tracks");
  await start.click();
  const separate = panel.getByRole("listitem").filter({ hasText: "separate tracks" });
  await expect(separate.getByRole("button", { name: "Download" })).toBeVisible({ timeout: 20_000 });
  await expect(separate.getByRole("button", { name: "Subtitles" })).toHaveCount(0);
  await page.screenshot({ path: "test-results/export-separate.png", fullPage: true });
  const [zip] = await Promise.all([
    page.waitForEvent("download"),
    separate.getByRole("button", { name: "Download" }).click(),
  ]);
  expect(zip.suggestedFilename()).toMatch(/^harbour-spot-r\d+\.zip$/);
  const listing = execFileSync("unzip", ["-Z1", await zip.path()], { encoding: "utf8" });
  expect(listing.trim().split("\n")).toEqual(["01 Voice.mp3", "01 Voice.srt", "01 Voice.vtt"]);

  await page.setViewportSize({ width: 390, height: 800 });
  await page.screenshot({ path: "test-results/export-narrow.png", fullPage: true });
  const overflow = await page.evaluate(() => document.documentElement.scrollWidth - window.innerWidth);
  expect(overflow).toBeLessThanOrEqual(0);
});
