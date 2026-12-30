import { expect, test } from "@playwright/test";
import { issueToken } from "./backend.ts";

test("connect another app with a key, and disconnect it", async ({ page, request }) => {
  await page.goto("/");
  await page.getByLabel("API token").fill(issueToken(`apps-${Date.now()}@example.com`));
  await page.getByRole("button", { name: "Sign in" }).click();
  await page.getByLabel("New workspace").fill("North Studio");
  await page.getByRole("button", { name: "Create workspace" }).click();
  await page.getByRole("link", { name: "Apps" }).click();

  await page.getByLabel("App name").fill("Client portal");
  await page.getByRole("button", { name: "Create key" }).click();
  const key = await page.getByLabel("Key for Client portal").inputValue();
  await page.screenshot({ path: "test-results/apps.png", fullPage: true });

  const workspaces = () => request.get("/api/v1/workspaces", { headers: { Authorization: `Bearer ${key}` } });
  expect((await (await workspaces()).json()).data).toMatchObject([
    { name: "North Studio", can_edit: true, can_manage: false },
  ]);

  await page.reload();
  const row = page.getByRole("list", { name: "Keys" }).getByRole("listitem");
  await expect(row).toContainText("last used");
  await row.getByRole("button", { name: "Revoke Client portal" }).click();
  await row.getByRole("button", { name: "Revoke Client portal" }).click();
  await expect(row).toHaveCount(0);
  expect((await workspaces()).status()).toBe(401);
});
