import { expect, test } from "@playwright/test";
import { issueToken } from "./backend.ts";
import { openTool } from "./tools.ts";

test("write a project, generate it, change one line and go back", async ({ page }) => {
  const token = issueToken(`e2e-${Date.now()}@example.com`);
  const problems: string[] = [];
  page.on("pageerror", (error) => problems.push(error.message));

  await page.goto("/");
  await page.getByLabel("API token").fill("wrong");
  await page.getByRole("button", { name: "Sign in" }).click();
  await expect(page.getByRole("alert")).toHaveText("Provide a valid API token.");
  await page.getByLabel("API token").fill(token);
  await page.getByRole("button", { name: "Sign in" }).click();

  await page.getByLabel("New workspace").fill("North Studio");
  await page.getByRole("button", { name: "Create workspace" }).click();
  await page.getByLabel("New project").fill("Harbour radio spot");
  await page.getByRole("button", { name: "Create project" }).click();
  await expect(page.getByRole("heading", { name: "Harbour radio spot" })).toBeVisible();

  await openTool(page, "Speakers");
  for (const [name, voice] of [
    ["Ana", "Mock-alto"],
    ["Tomás", "Mock-bass"],
  ] as const) {
    await page.getByLabel("New speaker").fill(name);
    await page.getByLabel("Voice", { exact: true }).selectOption(`mock/${voice.toLowerCase()}`);
    await page.getByRole("button", { name: "Add speaker" }).click();
    await expect(page.getByLabel("New speaker")).toHaveValue("");
  }
  await page.getByLabel("New track").fill("Voice");
  await page.getByRole("button", { name: "Add track" }).click();

  const segments = page.getByRole("region", { name: "Voice" }).locator("li.segment");
  const lines = ["The harbour opens at six.", "Bring a coat, the wind is up.", "Tickets are free on Sunday."];
  for (const [index, line] of lines.entries()) {
    await page.getByLabel("New segment text").fill(line);
    await page.getByRole("button", { name: "Add segment" }).click();
    await expect(segments).toHaveCount(index + 1);
  }

  // Generate everything, through the real queue.
  await page.getByRole("button", { name: "Generate 3 changed" }).click();
  await expect(page.getByText("Up to date")).toHaveCount(3, { timeout: 20_000 });
  await expect(page.getByRole("button", { name: "Nothing to generate" })).toBeDisabled();
  await expect(segments.nth(0).locator(".duration")).toHaveText(/^0:0\d\.\d$/);

  // The project plays from the start, then from a clip on the timeline, and stops by itself.
  const timeline = page.getByRole("region", { name: "Timeline" });
  const playheadAt = async () => {
    const [head, clip] = await Promise.all([
      timeline.locator(".playhead").boundingBox(),
      timeline.locator(".clip").nth(2).boundingBox(),
    ]);
    return head && clip ? head.x - clip.x : Number.NEGATIVE_INFINITY;
  };
  await expect(timeline.locator(".clip")).toHaveCount(3);
  await page.getByRole("button", { name: "Play project" }).click();
  await expect(timeline.locator(".playhead")).toBeVisible();
  expect(await playheadAt()).toBeLessThan(0);
  await expect(segments.nth(0)).toHaveAttribute("data-sounding");
  await timeline.getByRole("button", { name: "Play from “Tickets are free on Sunday.”" }).click();
  await expect.poll(playheadAt).toBeGreaterThan(5);
  await expect(segments.nth(2)).toHaveAttribute("data-sounding");
  await expect(segments.nth(0)).not.toHaveAttribute("data-sounding");
  await page.screenshot({ path: "test-results/playing.png" });
  await expect(page.getByRole("button", { name: "Play project" })).toBeVisible({ timeout: 10_000 });

  // The space bar does the same, but not while someone writes.
  await page.getByLabel("New segment text").press("Space");
  await expect(page.getByRole("button", { name: "Play project" })).toBeVisible();
  await page.getByLabel("New segment text").fill("");
  await page.getByRole("heading", { name: "Harbour radio spot" }).click();
  await page.keyboard.press("Space");
  await expect(timeline.locator(".playhead")).toBeVisible();
  await page.keyboard.press("Space");
  await expect(timeline.locator(".playhead")).toHaveCount(0);

  // One segment plays on its own, and starting another stops it.
  await segments.nth(0).getByRole("button", { name: "Play" }).click();
  await expect(segments.nth(0).getByRole("button", { name: "Stop" })).toBeVisible();
  await segments.nth(1).getByRole("button", { name: "Play" }).click();
  await expect(segments.nth(0).getByRole("button", { name: "Play" })).toBeVisible();

  // Clicking Regenerate right after typing must use the new text, and only that segment.
  const requests: string[] = [];
  page.on("request", (request) => {
    if (request.method() === "POST" && request.url().endsWith("/generations")) requests.push(request.url());
  });
  await segments.nth(1).getByLabel("Segment text").fill("Bring a hat.");
  await segments.nth(1).getByRole("button", { name: "Regenerate" }).click();
  await expect(segments.nth(1).getByText("Generating")).toBeVisible();
  await expect(page.getByText("Up to date")).toHaveCount(3, { timeout: 20_000 });
  expect(requests).toHaveLength(1);

  await segments.nth(0).getByLabel("Speaker").selectOption({ label: "Tomás" });
  await expect(segments.nth(0).getByText("Audio out of date")).toBeVisible();

  // Restore the point where the three original lines had just been generated.
  await openTool(page, "History");
  const history = page.getByRole("region", { name: "History" });
  await history
    .getByRole("button", { name: /Audio generated/ })
    .nth(1)
    .click();
  await expect(history.getByText("Change “Bring a hat.” to “Bring a coat, the wind is up.”")).toBeVisible();
  await page.screenshot({ path: "test-results/history.png", fullPage: true });
  await history.getByRole("button", { name: /^Restore revision/ }).click();
  await expect(segments.nth(1).getByLabel("Segment text")).toHaveValue(lines[1] as string);
  await expect(page.getByText("Up to date")).toHaveCount(3);
  expect(requests).toHaveLength(1);

  // Go back to the shorter take without generating, then to the matching one.
  const middle = segments.nth(1);
  await middle.getByRole("button", { name: "Takes" }).click();
  await expect(middle.getByRole("region", { name: "Takes" }).getByRole("listitem")).toHaveCount(2);
  await middle.getByRole("button", { name: "Use this take" }).click();
  await expect(middle.getByText("Audio out of date")).toBeVisible();
  await page.screenshot({ path: "test-results/takes.png", fullPage: true });
  await middle.getByRole("button", { name: "Use this take" }).click();
  await expect(middle.getByText("Up to date")).toBeVisible();
  await middle.getByRole("button", { name: "Takes" }).click();

  // Reorder, and move across tracks.
  await page.getByLabel("New track").fill("Intro");
  await page.getByRole("button", { name: "Add track" }).click();
  const intro = page.getByRole("region", { name: "Intro" });
  await intro.getByRole("button", { name: "Move up" }).click();
  await expect(page.locator("section.track").first()).toHaveAccessibleName("Intro");
  await segments.nth(1).getByRole("button", { name: "Move up" }).click();
  await expect(segments.nth(0).getByLabel("Segment text")).toHaveValue(lines[1] as string);
  await segments.nth(0).getByRole("button", { name: "Move up" }).click();
  await expect(intro.getByLabel("Segment text", { exact: true })).toHaveValue(lines[1] as string);
  await expect(segments).toHaveCount(2);
  await openTool(page, "Speakers");
  await page.getByLabel("Voice of Ana (mock)").selectOption("mock-tenor");
  await expect(page.getByText("The new voice applies to audio you generate from now on.")).toBeVisible();
  await page.screenshot({ path: "test-results/studio.png", fullPage: true });
  await intro.getByRole("button", { name: "Remove track" }).click();
  await expect(intro).toHaveCount(0);

  // Every take made above is accounted for.
  await page.getByRole("link", { name: "Projects" }).click();
  await page.getByText("This month: 4 takes, $0.00").click();
  await expect(page.getByRole("row", { name: /Harbour radio spot mock mock-tts-1 4/ })).toBeVisible();
  await page.getByRole("button", { name: "Set a monthly limit" }).click();
  await page.getByLabel("Monthly limit in US dollars").fill("25.50");
  await page.getByRole("button", { name: "Save limit" }).click();
  await expect(page.getByText("$0.00 of $25.50 spent this month.")).toBeVisible();
  await page.screenshot({ path: "test-results/usage.png" });
  await page.goBack();
  await expect(page.getByRole("heading", { name: "Harbour radio spot" })).toBeVisible();

  await page.setViewportSize({ width: 390, height: 800 });
  await page.screenshot({ path: "test-results/narrow.png" });
  const overflow = await page.evaluate(() => document.documentElement.scrollWidth - window.innerWidth);
  expect(overflow).toBeLessThanOrEqual(0);
  expect(problems).toEqual([]);
});
