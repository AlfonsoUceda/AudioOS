import { createHash } from "node:crypto";
import { createServer } from "node:http";
import type { AddressInfo } from "node:net";
import { expect, test } from "@playwright/test";
import { AudioOS, AudioOSError, verifyWebhook, type WebhookMessage } from "../../sdk/src/index.ts";
import { issueToken } from "./backend.ts";
import { wavTone } from "./tools.ts";

// No page is needed: this is another application, on a server.
test("another app makes a project, is told what happens and downloads the export", async ({ request }) => {
  const baseUrl = "http://localhost:3110";
  const owner = async (path: string, data: unknown) => {
    const response = await request.post(`${baseUrl}/api/v1${path}`, {
      headers: { Authorization: `Bearer ${token}` },
      data,
    });
    expect(response.ok()).toBe(true);
    return (await response.json()).data;
  };
  const token = issueToken(`sdk-${Date.now()}@example.com`);
  const { id: workspaceId } = await owner("/workspaces", { workspace: { name: "North Studio" } });

  let secret = "";
  const messages: WebhookMessage[] = [];
  const app = createServer(async (incoming, response) => {
    const body = Buffer.concat(await incoming.toArray()).toString();
    const message = await verifyWebhook({ body, headers: incoming.headers, secret }).catch(() => null);
    if (message) messages.push(message);
    response.writeHead(message ? 204 : 400).end();
  }).listen(0, "127.0.0.1");
  await new Promise((resolve) => app.once("listening", resolve));
  const url = `http://127.0.0.1:${(app.address() as AddressInfo).port}/`;
  const events = ["generation.succeeded", "render.succeeded", "workflow_run.awaiting_approval"];
  ({ secret } = await owner(`/workspaces/${workspaceId}/webhooks`, { webhook: { url, events } }));
  const key = await owner(`/workspaces/${workspaceId}/api_keys`, {
    api_key: { name: "App", role: "editor" },
  });

  const audioos = new AudioOS({ apiKey: key.token, baseUrl });
  expect(await audioos.workspace()).toMatchObject({ id: workspaceId, can_edit: true, can_manage: false });
  const [provider] = await audioos.providers();
  const speaker = await audioos.speakers.create(workspaceId, {
    name: "Ana",
    voices: [{ provider: provider?.name ?? "", voice_id: provider?.voices[0]?.id ?? "" }],
  });
  const project = await audioos.projects.create(workspaceId, { name: "Harbour spot" });
  const track = await audioos.tracks.create(project.id, { name: "Voice" });
  const segment = await audioos.segments.create(track.id, {
    text: "The harbour opens on Sunday.",
    speaker_id: speaker.id,
  });
  await audioos.segments.create(track.id, { text: "Bring a coat.", speaker_id: speaker.id });
  const recording = await audioos.assets.upload(workspaceId, new Blob([wavTone(2)]), {
    filename: "Waves.wav",
    terms: "Own recording",
  });
  const music = await audioos.tracks.create(project.id, { name: "Music" });
  expect(await audioos.segments.create(music.id, { asset_id: recording.id })).toMatchObject({
    kind: "audio",
    text: "Waves",
    audio_status: "current",
  });

  const missing = await audioos.renders.create(project.id).catch((error) => error);
  expect(missing).toBeInstanceOf(AudioOSError);
  expect(missing).toMatchObject({ code: "audio_missing", status: 422 });

  // The same key asks for the same speech, not for more.
  const idempotencyKey = `first-${segment.id}`;
  const generation = await audioos.generations.create(segment.id, {}, { idempotencyKey });
  expect((await audioos.generations.create(segment.id, {}, { idempotencyKey })).id).toBe(generation.id);
  await audioos.generations.wait(generation.id);
  await audioos.segments.setEffects(segment.id, [{ type: "radio" }]);

  const workflow = await audioos.workflows.create(workspaceId, {
    name: "Fill the gaps",
    steps: [{ operation: "generate_speech" }],
  });
  const run = await audioos.workflowRuns.start(project.id, workflow.id);
  const { status, approval } = await audioos.workflowRuns.wait(run.id);
  expect(status).toBe("awaiting_approval");
  expect(approval?.estimate).toMatchObject({ generations: 1 });
  expect((await audioos.approvals.list(workspaceId, { status: "pending" }).all()).length).toBe(1);
  await owner(`/approvals/${approval?.id}/approve`, {});
  expect((await audioos.workflowRuns.wait(run.id)).status).toBe("succeeded");

  const render = await audioos.renders.create(project.id, { format: "mp3", gap_ms: 0 });
  const { asset_id, has_subtitles } = await audioos.renders.wait(render.id);
  expect(has_subtitles).toBe(true);
  expect(await audioos.renders.subtitles(render.id, "srt")).toContain("Bring a coat.");
  const asset = await audioos.assets.get(asset_id);
  const file = Buffer.from(await (await audioos.assets.download(asset_id)).arrayBuffer());
  expect(createHash("sha256").update(file).digest("hex")).toBe(asset.sha256);

  await expect
    .poll(() => messages.map(({ type }) => type).sort(), { timeout: 15_000 })
    .toEqual([
      "generation.succeeded",
      "generation.succeeded",
      "render.succeeded",
      "workflow_run.awaiting_approval",
    ]);
  expect(messages.find(({ type }) => type === "render.succeeded")?.data).toMatchObject({
    id: render.id,
    project_id: project.id,
    asset_id,
  });

  expect((await audioos.projects.list(workspaceId).all()).map(({ id }) => id)).toEqual([project.id]);
  const history = await audioos.revisions.list(project.id).all();
  expect(history.length).toBe(render.revision);
  await audioos.segments.remove(segment.id);
  expect((await audioos.projects.get(project.id)).tracks[0]?.segments).toHaveLength(1);
  const restored = await audioos.revisions.restore(project.id, render.revision);
  expect(restored.tracks[0]?.segments[0]).toMatchObject({ id: segment.id, playback: { status: "ready" } });
  app.close();
});
