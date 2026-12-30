import { expect, test } from "@playwright/test";
import { issueToken } from "./backend.ts";
import { openTool, wavTone } from "./tools.ts";

test("music from a file is trimmed, timed under a voice and exported", async ({ page }) => {
  await page.goto("/");
  await page.getByLabel("API token").fill(issueToken(`spot-${Date.now()}@example.com`));
  await page.getByRole("button", { name: "Sign in" }).click();
  await page.getByLabel("New workspace").fill("North Studio");
  await page.getByRole("button", { name: "Create workspace" }).click();
  await page.getByLabel("New project").fill("Harbour radio spot");
  await page.getByRole("button", { name: "Create project" }).click();
  await page.getByLabel("New track").fill("Music");
  await page.getByRole("button", { name: "Add track" }).click();

  const music = page.getByRole("region", { name: "Music" });
  await music.getByRole("button", { name: "Add an audio file" }).click();
  const dialog = page.getByRole("dialog");
  await dialog.getByLabel("File").setInputFiles({
    name: "notes.wav",
    mimeType: "audio/wav",
    buffer: Buffer.from("not audio"),
  });
  await dialog.getByRole("button", { name: "Add audio" }).click();
  await expect(dialog.getByRole("alert")).toContainText("could not be read as audio");
  await dialog
    .getByLabel("File")
    .setInputFiles({ name: "Sea waves.wav", mimeType: "audio/wav", buffer: wavTone(8) });
  await dialog.getByLabel("Licence").fill("Own recording");
  await dialog.getByRole("button", { name: "Add audio" }).click();
  await expect(dialog).toHaveCount(0);

  const waves = music.locator("li.segment");
  await expect(waves.getByLabel("Audio name")).toHaveValue("Sea waves");
  await expect(waves.locator(".duration")).toHaveText("0:08.0");
  await waves.getByText("Effects").click();
  await waves.getByLabel("Add effect").selectOption("trim");
  await waves.getByLabel("Keep").fill("3");
  await waves.getByLabel("Keep").press("Enter");
  await expect(waves.locator(".duration")).toHaveText("0:03.0", { timeout: 20_000 });
  await expect(page.getByText("of 0:03.0")).toBeVisible();
  await page.screenshot({ path: "test-results/spot-music.png" });

  // A voice comes in after a second, and the music goes down under it.
  await openTool(page, "Speakers");
  await page.getByLabel("New speaker").fill("Ana");
  await page.getByLabel("Voice", { exact: true }).selectOption("mock/mock-alto");
  await page.getByRole("button", { name: "Add speaker" }).click();
  await page.getByLabel("New track").fill("Voice");
  await page.getByRole("button", { name: "Add track" }).click();
  const voice = page.getByRole("region", { name: "Voice" });
  await voice.getByLabel("New segment text").fill("Open at six.");
  await voice.getByRole("button", { name: "Add segment" }).click();
  await page.getByRole("button", { name: "Generate 1 changed" }).click();
  await expect(voice.getByText("Up to date")).toBeVisible({ timeout: 20_000 });
  await voice.getByLabel("Starts at").fill("1");
  await voice.getByLabel("Starts at").press("Enter");
  await music.getByLabel("While other tracks play").selectOption("12");
  const clip = page.getByRole("button", { name: "Play from “Open at six.”" });
  await expect(clip).toHaveAttribute("style", /left: 33\.\d+%/);
  await page.reload();
  await expect(voice.getByLabel("Starts at")).toHaveValue("1");
  await expect(music.getByLabel("While other tracks play")).toHaveValue("12");
  await page.getByRole("button", { name: "Play project" }).click();
  await expect(page.locator(".playhead")).toBeVisible();
  await expect(page.locator(".playhead")).toHaveCount(0, { timeout: 10_000 });
  await page.screenshot({ path: "test-results/spot-timing.png" });

  // The rest of the script is pasted, with a name nobody has yet and one that is not a name.
  await voice.getByRole("button", { name: "Add lines below" }).click();
  const script = page.getByRole("dialog", { name: "Add lines to Voice" });
  await script
    .getByLabel("Script")
    .fill("Every day of the week.\n\nTOMÁS: Bring a coat.\nAna: Tickets are free.\nNote: on Sundays only.");
  await script.getByLabel("Speaker for Note").selectOption("Not a name, keep it in the text");
  await expect(script.getByLabel("Voice for TOMÁS", { exact: true })).toHaveValue(/^mock\/(?!mock-alto)/);
  await expect(script.getByLabel("Speaker for Ana")).toHaveValue(/-/); // Already a speaker.
  await page.screenshot({ path: "test-results/spot-script.png" });
  await script.getByLabel("Place").selectOption("At the start");
  await script.getByRole("button", { name: "Add 4 lines" }).click();
  await expect(script).toHaveCount(0);
  const texts = () =>
    voice
      .getByLabel("Segment text", { exact: true })
      .evaluateAll((all) => all.map((area) => (area as HTMLTextAreaElement).value));
  await expect
    .poll(texts)
    .toEqual([
      "Every day of the week.",
      "Bring a coat.",
      "Tickets are free.",
      "Note: on Sundays only.",
      "Open at six.",
    ]);
  await expect(voice.locator("li.segment").nth(1).getByLabel("Speaker").locator("option:checked")).toHaveText(
    "TOMÁS",
  );
  await page.getByRole("button", { name: "Generate 4 changed" }).click();
  await expect(voice.getByText("Up to date")).toHaveCount(5, { timeout: 20_000 });
  await page.screenshot({ path: "test-results/spot-full.png" });

  await openTool(page, "Export");
  await page.getByRole("button", { name: /^Export revision/ }).click();
  await expect(page.getByRole("button", { name: "Download" })).toBeVisible({ timeout: 30_000 });
});
