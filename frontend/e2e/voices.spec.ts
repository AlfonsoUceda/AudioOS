import { expect, test } from "@playwright/test";
import { issueToken } from "./backend.ts";
import { openTool } from "./tools.ts";

test("hear a voice before choosing it, and correct how it says a name", async ({ page }) => {
  await page.goto("/");
  await page.getByLabel("API token").fill(issueToken(`voices-${Date.now()}@example.com`));
  await page.getByRole("button", { name: "Sign in" }).click();
  await page.getByLabel("New workspace").fill("North Studio");
  await page.getByRole("button", { name: "Create workspace" }).click();
  await page.getByLabel("New project").fill("Harbour radio spot");
  await page.getByRole("button", { name: "Create project" }).click();

  await openTool(page, "Speakers");
  await page.getByLabel("Voice", { exact: true }).selectOption("mock/mock-bass");
  await page.getByRole("button", { name: "Hear this voice" }).click();
  await expect(page.getByRole("button", { name: "Stop", exact: true })).toBeVisible({ timeout: 15_000 });
  // It stops by itself.
  await expect(page.getByRole("button", { name: "Hear this voice" })).toBeVisible({ timeout: 15_000 });
  await page.getByLabel("New speaker").fill("Ana");
  await page.getByRole("button", { name: "Add speaker" }).click();
  // The same voice was already made, so this one plays at once.
  await page.getByRole("button", { name: "Hear the voice of Ana" }).click();
  await page.getByRole("button", { name: "Stop", exact: true }).click();

  await page.getByLabel("New track").fill("Voice");
  await page.getByRole("button", { name: "Add track" }).click();
  await page.getByLabel("New segment text").fill("Welcome to Uceda.");
  await page.getByRole("button", { name: "Add segment" }).click();
  await page.getByRole("button", { name: "Generate 1 changed" }).click();
  await expect(page.getByText("Up to date")).toBeVisible({ timeout: 20_000 });
  const duration = page.locator("li.segment .duration");
  const before = await duration.textContent();

  const pronunciation = page.getByRole("region", { name: "Pronunciation" });
  await pronunciation.getByLabel("Written").fill("Uceda");
  await pronunciation.getByLabel("Sounds like").fill("oo theh da");
  await pronunciation.getByRole("button", { name: "Hear how it sounds" }).click();
  await expect(pronunciation.getByRole("button", { name: "Stop" })).toBeVisible({ timeout: 15_000 });
  await pronunciation.getByRole("button", { name: "Add pronunciation" }).click();
  await expect(pronunciation.getByLabel("Uceda sounds like")).toHaveValue("oo theh da");
  await page.screenshot({ path: "test-results/voices.png" });
  await expect(page.getByText("Up to date")).toBeVisible(); // Existing audio stays in use.
  await pronunciation.getByRole("button", { name: "Generate the 1 line with it again" }).click();
  // Three words instead of one take longer, and the script keeps the real spelling.
  await expect(duration).not.toHaveText(before ?? "", { timeout: 20_000 });
  await expect(page.getByLabel("Segment text", { exact: true })).toHaveValue("Welcome to Uceda.");

  await pronunciation.getByRole("button", { name: "Remove the pronunciation of Uceda" }).click();
  await expect(pronunciation.getByLabel("Uceda sounds like")).toHaveCount(0);
  await page.getByRole("link", { name: "Projects" }).click();
  await expect(page.getByText(/2 takes and 2 voice previews/)).toBeVisible();
});
