import { createHmac } from "node:crypto";
import { expect, test } from "vitest";
import { verifyWebhook, WebhookVerificationError } from "../src/index.ts";

const key = Buffer.from("a key of thirty-two bytes, or so.");
const secret = `whsec_${key.toString("base64")}`;
const body = JSON.stringify({
  type: "webhook.test",
  timestamp: "2026-12-30T12:00:00Z",
  data: { workspace_id: "é" },
});

function message({ age = 0, sent = body } = {}) {
  const timestamp = String(Math.floor(Date.now() / 1000) - age);
  const signature = createHmac("sha256", key).update(`m1.${timestamp}.${sent}`).digest("base64");
  return {
    "webhook-id": "m1",
    "webhook-timestamp": timestamp,
    "webhook-signature": `v1,${signature}`,
  };
}

test("a message from AudioOS is returned with its id", async () => {
  const headers = message();
  const expected = { id: "m1", type: "webhook.test", data: { workspace_id: "é" } };
  expect(await verifyWebhook({ body, headers, secret })).toMatchObject(expected);
  expect(await verifyWebhook({ body, headers: new Headers(headers), secret })).toMatchObject(expected);
  const several = { ...headers, "webhook-signature": `v1a,x v1,!!! ${headers["webhook-signature"]}` };
  expect(await verifyWebhook({ body, headers: several, secret })).toMatchObject(expected);
});

test.each([
  ["another body", { body: `${body} `, headers: message() }],
  ["another secret", { body, headers: message(), secret: `whsec_${btoa("wrong")}` }],
  ["another id", { body, headers: { ...message(), "webhook-id": "m2" } }],
  ["an old message", { body, headers: message({ age: 310 }) }],
  ["a message from the future", { body, headers: message({ age: -310 }) }],
  ["a time that is not a number", { body, headers: { ...message(), "webhook-timestamp": "soon" } }],
  ["an unknown signature", { body, headers: { ...message(), "webhook-signature": "v2,abc" } }],
  ["no signature", { body, headers: { ...message(), "webhook-signature": undefined } }],
])("%s is refused", async (_, request) => {
  await expect(verifyWebhook({ secret, ...request })).rejects.toThrow(WebhookVerificationError);
});
