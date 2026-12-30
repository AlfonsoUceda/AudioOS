import { expect, test } from "@playwright/test";
import { issueToken } from "./backend.ts";

test("invite someone, who joins with the link and then signs in again", async ({ page, browser }) => {
  const stamp = Date.now();
  await page.goto("/");
  await page.getByLabel("API token").fill(issueToken(`owner-${stamp}@example.com`));
  await page.getByRole("button", { name: "Sign in" }).click();
  await page.getByLabel("New workspace").fill("North Studio");
  await page.getByRole("button", { name: "Create workspace" }).click();
  await page.getByRole("link", { name: "People" }).click();

  const guest = `vera-${stamp}@example.com`;
  await page.getByLabel("Email").fill(guest);
  await page.getByLabel("Role", { exact: true }).selectOption("viewer");
  await page.getByRole("button", { name: "Create link" }).click();
  const link = await page.getByLabel(`Link for ${guest}`).inputValue();
  await expect(page.getByRole("region", { name: "Waiting to join" }).getByText(guest)).toBeVisible();
  await page.screenshot({ path: "test-results/people.png", fullPage: true });

  // Another browser, so nothing of the owner's session is there.
  const other = await (await browser.newContext({ viewport: { width: 390, height: 800 } })).newPage();
  const addresses: string[] = [];
  other.on("request", (request) => addresses.push(request.url()));
  await other.goto(link);
  await expect(other.getByRole("heading", { name: "Join North Studio" })).toBeVisible();
  await other.getByLabel("Your name").fill("Vera");
  await other.screenshot({ path: "test-results/join.png", fullPage: true });
  await other.getByRole("button", { name: "Join" }).click();
  const token = await other.getByLabel("Your token").inputValue();
  await other.getByRole("button", { name: /^I saved it/ }).click();
  const workspace = other.getByRole("region", { name: "North Studio" });
  await expect(workspace).toBeVisible();
  await expect(other.getByRole("link", { name: "People" })).toHaveCount(0);
  await expect(other.getByLabel("New project")).toHaveCount(0);
  expect(addresses.filter((address) => address.includes("aoi_"))).toEqual([]);

  await other.getByRole("button", { name: "Sign out" }).click();
  await other.getByLabel("API token").fill(token);
  await other.getByRole("button", { name: "Sign in" }).click();
  await expect(workspace).toBeVisible();
  await other.goto(link);
  await other.reload();
  await expect(other.getByRole("alert")).toContainText("already used");

  // The owner lets Vera edit, and then removes them.
  await page.reload();
  const row = page.getByRole("list", { name: "Members" }).getByRole("listitem").filter({ hasText: "Vera" });
  await row.getByLabel("Role of Vera").selectOption("editor");
  await expect(row.getByLabel("Role of Vera")).toHaveValue("editor");
  await other.goto("/");
  await expect(other.getByLabel("New project")).toBeVisible();
  await row.getByRole("button", { name: "Remove Vera" }).click();
  await expect(row).toHaveCount(0);

  // Vera has an account now, so joining again needs a sign-in.
  await page.getByLabel("Email").fill(guest);
  await page.getByRole("button", { name: "Create link" }).click();
  const second = await page.getByLabel(`Link for ${guest}`).inputValue();
  await other.reload();
  await expect(workspace).toHaveCount(0);
  await other.getByRole("button", { name: "Sign out" }).click();
  await other.goto(second);
  await expect(other.getByText("You already have an account.")).toBeVisible();
  await other.getByLabel("API token").fill(token);
  await other.getByRole("button", { name: "Sign in" }).click();
  await other.getByRole("button", { name: "Join" }).click();
  await expect(workspace).toBeVisible();
});
