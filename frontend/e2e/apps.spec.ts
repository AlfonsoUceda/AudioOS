import { createServer } from "node:http";
import type { AddressInfo } from "node:net";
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

test("tell another app when something happens", async ({ page }) => {
  let answer = 500;
  const received: { type: string }[] = [];
  const app = createServer(async (request, response) => {
    const chunks = await request.toArray();
    received.push(JSON.parse(Buffer.concat(chunks).toString()));
    response.writeHead(answer).end();
  }).listen(0, "127.0.0.1");
  await new Promise((resolve) => app.once("listening", resolve));

  await page.goto("/");
  await page.getByLabel("API token").fill(issueToken(`webhooks-${Date.now()}@example.com`));
  await page.getByRole("button", { name: "Sign in" }).click();
  await page.getByLabel("New workspace").fill("North Studio");
  await page.getByRole("button", { name: "Create workspace" }).click();
  await page.getByRole("link", { name: "Apps" }).click();

  const url = `http://127.0.0.1:${(app.address() as AddressInfo).port}/hooks`;
  await page.getByLabel("Web address").fill(url);
  await page.getByLabel("Speech is ready").check();
  await page.getByRole("button", { name: "Add webhook" }).click();
  await expect(page.getByLabel(`Signing secret for ${url}`)).toHaveValue(/^whsec_/);

  const row = page.getByRole("list", { name: "Addresses" }).getByRole("listitem").first();
  await expect(row).toContainText("Export is ready, Workflow waits for approval, Speech is ready");
  await row.getByRole("button", { name: "Send a test" }).click();
  const message = row.getByRole("list", { name: "Messages" }).getByRole("listitem").first();
  await expect(message).toContainText("Answered with status 500. Next try", { timeout: 15_000 });
  await page.screenshot({ path: "test-results/webhooks.png", fullPage: true });
  answer = 200;
  await expect(message).toContainText("Received", { timeout: 25_000 });
  expect(received.map(({ type }) => type)).toEqual(["webhook.test", "webhook.test"]);

  await row.getByRole("button", { name: "Switch off" }).click();
  await expect(row).toContainText("Switched off.");
  await row.getByRole("button", { name: "Remove webhook" }).click();
  await row.getByRole("button", { name: "Remove webhook" }).click();
  await expect(page.getByRole("list", { name: "Addresses" })).toHaveCount(0);
  app.close();
});
