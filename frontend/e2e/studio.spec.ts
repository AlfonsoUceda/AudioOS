import { expect, test } from "@playwright/test";
import { issueToken } from "./backend.ts";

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

  // Playing all moves through the segments one at a time.
  await page.getByRole("button", { name: "Play all" }).click();
  await expect(segments.nth(0).getByRole("button", { name: "Stop" })).toBeVisible();
  await expect(segments.nth(1).getByRole("button", { name: "Stop" })).toBeVisible({ timeout: 10_000 });
  await expect(segments.nth(0).getByRole("button", { name: "Play" })).toBeVisible();
  await page.locator("header").getByRole("button", { name: "Stop" }).click();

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
  await page.screenshot({ path: "test-results/studio.png", fullPage: true });

  // Restore the point where the three original lines had just been generated.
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

  await page.setViewportSize({ width: 390, height: 800 });
  await page.screenshot({ path: "test-results/narrow.png" });
  const overflow = await page.evaluate(() => document.documentElement.scrollWidth - window.innerWidth);
  expect(overflow).toBeLessThanOrEqual(0);
  expect(problems).toEqual([]);
});
