# Architecture

A Rails 8.1 modular monolith (API only) on PostgreSQL. The studio in `frontend/` is a separate React application that uses only the public API. `sdk/` is a TypeScript client for other applications ([ADR-014](decisions/ADR-014-sdk.md)). [ADR-001](decisions/ADR-001-architecture.md) explains the choices.

```
HTTP -> controllers -> operations -> models -> PostgreSQL
                          |
                          +-> job -> provider adapter -> ffprobe -> object storage
```

## Layers in `backend/app`

| Directory | Responsibility |
| --- | --- |
| `controllers/api/v1` | Authenticate, find records inside the user's workspaces, check the role, call one operation |
| `presenters/api/v1` | The public JSON shape |
| `operations` | All business logic, grouped by domain module (`Projects`, `Segments`, `Generations`, `Revisions`...) |
| `jobs` | Thin wrappers that run an operation in the background |
| `agents` | The tools an agent may use, and the planners that propose steps |
| `workflows` | The operations and facts a workflow can use |
| `providers` | Speech provider adapters and their registry |
| `processing` | Audio tooling (FFmpeg). Knows nothing about the domain |
| `models` | Persistence, validation and small derived facts |

Controllers, jobs and agent tools all call the same operations. Models have no callbacks with side effects.

## Changing a project

Every change to project content goes through `Revisions::Commit`. It locks the project row, applies the change, and records an immutable revision in the same transaction. See [ADR-004](decisions/ADR-004-revisions.md).

## Generating speech

1. `Generations::Request` picks the provider if none was named, checks the provider's capabilities and the speaker's voice, applies the workspace's pronunciations, copies the inputs into a `queued` generation, and enqueues a job in the same transaction.
2. `Generations::Execute` claims the generation, so a duplicate job does nothing, and calls the provider with no transaction open.
3. The call is recorded as a `UsageRecord` at once, because the provider charges even if the audio is then rejected. Before the call, and when the request is accepted, `Usage::Limit` checks the workspace's [spending limit](decisions/ADR-011-spending-limits.md). `VoicePreviews` does the same for a voice someone wants to hear, without a project or retries.
4. `ffprobe` measures the returned audio. Unreadable audio fails the generation.
5. The file goes to storage. One transaction then writes the asset, marks the generation `succeeded`, selects it on the segment, and commits a revision.

| Situation | Behaviour |
| --- | --- |
| Client repeats a request with the same `Idempotency-Key` | The original generation is returned |
| Temporary provider failure | Retried after 2, 4 and 8 seconds, then failed |
| Permanent provider failure | Failed at once, with the provider's code |
| Provider disabled while the generation waits | Failed as `unknown_provider`. Not sent elsewhere, because the voice would change |
| Worker dies mid-run | Failed as `stalled` after 15 minutes. Not repeated, because the provider may have charged |
| Text or speaker changed while running | Audio kept in the history, not selected |
| Older take finishes after a newer one | Audio kept, the newer take stays selected |

## Uploading audio

`Assets::Upload` measures the file with `ffprobe`, which may only use its readers for a few plain audio formats, then stores the original with its provenance and licence. `Segments::Create` places it on a track. See [ADR-016](decisions/ADR-016-uploaded-audio.md).

## Applying effects

1. `Segments::SetEffects` checks the list against the catalogue in `AudioProcessing::Effects` and stores it on the segment, in a revision. `Tracks::SetEffects` does the same for a whole track.
2. `Effects::Prepare` finds or queues the `ProcessedTake` for that audio and list. The list is the segment's effects followed by its track's. It also runs when a new take is selected, when a segment moves and when a revision is restored.
3. `Effects::Process` runs FFmpeg on a copy and stores the result as a new asset, whose provenance names the source, the effects and the engine version.

Unlike speech generation this costs nothing per run, so work left by a dead worker is repeated, up to 3 attempts. See [ADR-006](decisions/ADR-006-effects-and-rendering.md).

## Exporting a project

1. `Renders::Request` reads a revision, refuses it if audio is missing or outdated, and queues a `Render`.
2. `Renders::Arrangement` decides which audio plays, with which effects, on which track and in which order.
3. `AudioProcessing::Mixdown` applies the effects to the original takes, places them after their pauses, lowers the tracks that go under others (`Ducking`), mixes the tracks, sets the loudness, limits peaks and encodes the file. It knows nothing about the domain.
4. For separate files, `Renders::Package` packs what `Mixdown` makes of each track or segment into a ZIP.
5. The render stores when each segment starts and ends. `Renders::Subtitles` makes subtitles from that when they are asked for.

A render depends only on its revision and settings, so it can be repeated after a crash and never changes under a client.

## Editing with the agent

1. `Agents::Request` stores the instruction and queues a job.
2. `Agents::DraftPlan` gives the planner the project's context and gets back steps. Each step names a tool from `AgentTools`.
3. `Agents::Run` checks the arguments, runs the steps in a transaction, records what changed and rolls back. Speech generation is only checked, not run. The result is the preview.
4. A person approves. `Agents::Approve` runs the same steps for real, as one revision, unless the project's content has changed since.

A planner has no access to the database and a tool can only reach records of its own project and workspace. See [ADR-007](decisions/ADR-007-agent-editing.md).

## Running a workflow

1. `Workflows::Start` copies the workflow's steps into a `WorkflowRun` and queues a job.
2. `Workflows::Advance` performs steps until one has to wait. An operation returns `done`, `waiting`, `failed` or `needs_approval`.
3. While a generation or export runs, the run looks again every 2 to 30 seconds.
4. When a person must decide, the run stops until `Workflows::Decide` records the answer, which also continues the run.

Generating speech always needs approval. See [ADR-008](decisions/ADR-008-workflows.md).

## Telling other applications

1. The operation that ends a generation, render or workflow run calls `Webhooks::Publish` in the same transaction. That writes a `WebhookDelivery` and its job for each endpoint that wants the event.
2. `Webhooks::Deliver` saves when it will try again, then sends. A worker that dies loses nothing, but a message can arrive twice.
3. `Webhooks::Post` refuses addresses that are not public and connects to the address it checked.

The `webhooks` queue has a worker process of its own, so a slow receiver cannot delay audio. See [ADR-013](decisions/ADR-013-webhooks.md).

## Studio (`frontend/src`)

| Directory | Responsibility |
| --- | --- |
| `api` | HTTP client, resource types, and one TanStack Query hook per operation |
| `pages` | Sign in, join, the workspace frame, project list, project, workflows, people, apps |
| `styles` | Design tokens and shared elements, workspace pages, studio. See [ADR-015](decisions/ADR-015-interface.md) |
| `studio` | The editor: script, tools (assistant, speakers, workflows, export, history), playback and timeline |

- Server data lives only in TanStack Query. Zustand holds the session and the player, which ensures one thing sounds at a time.
- While a generation runs, the project is polled every second.
- Generating waits for unsaved edits first, so audio is never made from the previous text.
- `studio/layout.ts` places the segments: tracks play together from zero, and segments follow each other with a 250 ms gap or their own pause. `studio/ducking.ts` lowers tracks under others. The timeline and the project preview share it, and they must match `Mixdown` and `Ducking`.
- Audio is downloaded once per asset. Single segments and takes play with wavesurfer.js, and the whole project is scheduled with the Web Audio API. In production the storage bucket must allow the studio's origin through CORS.

## Security

- Bearer tokens, stored as SHA-256 digests, can expire or be revoked.
- An API key is a token limited to one workspace and role. It cannot manage the workspace or approve anything. See [ADR-012](decisions/ADR-012-api-keys.md).
- Lookups start from the user's memberships. Another workspace's record returns 404, like a missing one.
- Owners and editors can write. Viewers can only read. Only the owner sees and manages people.
- An invitation's token is stored as a digest and works once. It travels after `#` in the link and in request bodies, so it stays out of logs. See [ADR-010](decisions/ADR-010-invitations.md).
- Audio is private. Downloads redirect to a signed URL that expires after 5 minutes. Rails' default Active Storage routes are disabled.
- Segment text and credentials are filtered from request logs. SQL logging, which includes text, is on only in development.
- The studio keeps the token in the browser tab's session storage. This suits development; real sign-in is still to be designed.
- Secrets come from environment variables. The repository holds none.

## Observability

Domain events are written as JSON log lines through `Rails.event`, with a correlation ID that follows a request into its job. `audioos.generation.*` events carry provider, latency, attempt, file size and cost. `audioos.effects.*` and `audioos.render.*` events carry processing time, attempt and file size. `audioos.workflow_run.*`, `audioos.workflow_step.*` and `audioos.approval.*` events follow workflows, and `audioos.webhook.*` events every attempt to send a message. OpenTelemetry export and error tracking are not set up yet.

## Intended production shape

Google Cloud: Cloud Run for the API and the worker (`bin/jobs`), Cloud SQL, Cloud Storage and Secret Manager. None of it has been built or tested, and nothing is deployed.
