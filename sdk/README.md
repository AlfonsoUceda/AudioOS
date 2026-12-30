# AudioOS SDK for TypeScript

Use AudioOS from another application: create projects, generate speech, run workflows and download exports. It has no dependencies and needs Node.js 22 or newer.

It is not published. To use it in a project on the same computer:

```sh
cd sdk && npm ci && npm pack          # makes audioos-0.1.0.tgz
cd ../../your-app && npm install ../audioos/sdk/audioos-0.1.0.tgz
```

## Start

A workspace's owner makes an API key in the studio, on the workspace's **Apps** page. Keep it on a server, never in a web page.

```ts
import { AudioOS } from "audioos";

const audioos = new AudioOS({ apiKey: process.env.AUDIOOS_KEY!, baseUrl: "http://localhost:3000" });

const workspace = await audioos.workspace();
const [speaker] = await audioos.speakers.list(workspace.id).all();
const project = await audioos.projects.create(workspace.id, { name: "Radio spot" });
const track = await audioos.tracks.create(project.id, { name: "Voice" });
const segment = await audioos.segments.create(track.id, { text: "Welcome.", speaker_id: speaker.id });

const generation = await audioos.generations.create(segment.id); // Can cost money.
await audioos.generations.wait(generation.id);

const render = await audioos.renders.create(project.id, { format: "mp3", loudness_lufs: -16 });
const { asset_id } = await audioos.renders.wait(render.id);
const file = await audioos.assets.download(asset_id);
await writeFile("spot.mp3", file.body!); // From node:fs/promises
```

Fields have the same names as in the [API](../docs/API.md), which also explains every value.

## Your own audio

```ts
const file = await openAsBlob("music.mp3"); // From node:fs
const music = await audioos.assets.upload(workspace.id, file, {
  filename: "music.mp3",
  terms: "Bought by the client",
});
await audioos.segments.create(track.id, { asset_id: music.id });
```

## Lists

Lists are read page by page while you use them. `all()` returns everything at once.

```ts
for await (const project of audioos.projects.list(workspace.id)) console.log(project.name);
```

## Errors

Every failure is an `AudioOSError` with a `code`, such as `audio_missing` or `spending_limit_reached`, and the HTTP `status`. `wait` also throws one when the work fails. Without an answer, the code is `network` or `timeout`.

Temporary problems are tried twice more, but only for requests that are safe to repeat. Speech is never paid for twice. When AudioOS says there were too many requests, the SDK waits, up to a minute each time. Set `maxRetries: 0` to decide yourself.

## Approvals

A key cannot approve anything. When a workflow or the assistant needs a decision, `wait` returns with the status `awaiting_approval`, and a person decides in the studio.

## Webhooks

Instead of waiting, let AudioOS tell you. The owner adds your address on the Apps page and gives you its signing secret.

```ts
import { verifyWebhook } from "audioos";

// A handler with the standard Request and Response, as in Hono, Next.js, Deno or Bun.
export async function POST(request: Request) {
  const message = await verifyWebhook({
    body: await request.text(), // As it arrived, not parsed.
    headers: request.headers,
    secret: process.env.AUDIOOS_WEBHOOK_SECRET!,
  }).catch(() => null);
  if (!message) return new Response(null, { status: 400 });

  if (message.type === "render.succeeded") await queueDownload(message.data.asset_id);
  return new Response(null, { status: 204 });
}
```

Answer within 10 seconds and do slow work afterwards. A message can arrive twice, with the same `id`.

## Development

`npm test`, `npm run format`, `npm run typecheck`. `frontend/e2e/sdk.spec.ts` tries the SDK against a real backend.
