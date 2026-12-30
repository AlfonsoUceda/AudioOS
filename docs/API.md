# API v1

Base path: `/api/v1`. Send `Authorization: Bearer <token>` and JSON bodies. Successful responses wrap the result in `data`.

Lists accept `page` and `per_page` (default 25, at most 100), and add `meta` next to `data`: `page`, `per_page` and `has_more`.

There are two kinds of token. A personal token is what a person signs in with, and reaches all their workspaces. An [API key](#api-keys) is for another application.

Applications in TypeScript or JavaScript can use the [SDK](../sdk/README.md).

## Endpoints

| Method and path | Purpose |
| --- | --- |
| `GET /providers` | Available providers, models, options and voices |
| `GET, POST /workspaces`, `GET /workspaces/:id` | Workspaces. The creator becomes owner |
| `PATCH /workspaces/:id` | Set or remove the monthly [spending limit](#spending-limit). Owner only |
| `GET /workspaces/:id/memberships`, `PATCH, DELETE /memberships/:id` | Who is in a workspace. Owner only |
| `GET, POST /workspaces/:id/invitations`, `DELETE /invitations/:id` | Open invitations. Owner only. `POST` returns the `token`, once |
| `GET, POST /workspaces/:id/api_keys`, `DELETE /api_keys/:id` | API keys that work. Owner only. `POST` returns the `token`, once. `DELETE` revokes |
| `GET, POST /workspaces/:id/webhooks`, `GET, PATCH, DELETE /webhooks/:id` | [Webhooks](#webhooks). Owner only. `POST` returns the `secret`, once |
| `POST /webhooks/:id/test` | Send a harmless `webhook.test` message. Returns 202 |
| `GET /webhooks/:id/deliveries`, `POST /webhook_deliveries/:id/retry` | What was sent in the last 30 days, and send it again |
| `POST /invitations/lookup`, `POST /invitations/accept` | See and use an invitation. The only endpoints that work without signing in |
| `GET, POST /workspaces/:id/speakers`, `GET /speakers/:id` | Speakers |
| `PUT /speakers/:id/voices/:provider` | Set a speaker's voice for a provider |
| `GET, POST /workspaces/:id/pronunciations`, `PATCH, DELETE /pronunciations/:id` | How voices say [names and words](#pronunciations) |
| `POST /workspaces/:id/voice_previews`, `GET /voice_previews/:id` | [Hear a voice](#voice-previews) before choosing it. Returns 202, or 200 with the existing one |
| `GET, POST /workspaces/:id/projects` | Projects |
| `GET /workspaces/:id/usage?from=2026-12-01&to=2026-12-31` | Usage and cost of speech and the assistant, and the spending limit |
| `GET, PATCH /projects/:id` | A project. `GET` includes its tracks and segments |
| `POST /projects/:id/tracks` | Add a track |
| `POST /tracks/:id/script` | Add up to 500 lines of speech in one revision |
| `PATCH, DELETE /tracks/:id` | Rename a track or set how it is [lowered under others](#timing), or remove it with its segments. Reversible by restoring a revision |
| `POST /tracks/:id/move`, `POST /segments/:id/move` | Change the order. A segment can also move to another track of the project |
| `POST /workspaces/:id/assets` | [Upload](#uploads) music, a sound or a recording |
| `POST /tracks/:id/segments` | Add speech or an uploaded file at the end of a track |
| `GET, PATCH, DELETE /segments/:id` | A segment. Deleting is reversible by restoring a revision |
| `PUT /segments/:id/effects` | Replace a segment's effects |
| `PUT /tracks/:id/effects` | Replace the effects of a whole track |
| `GET /effects` | Available effects, the range of each parameter, and whether it works on segments, tracks or both (`targets`) |
| `POST /segments/:id/generations` | Generate speech. Returns 202 |
| `GET /segments/:id/generations`, `GET /generations/:id` | Takes and their status |
| `POST /generations/:id/select` | Put an earlier take back in use. Returns the segment |
| `POST /projects/:id/renders` | Export the project as one file, or as a ZIP of separate files. Returns 202, or 200 with the existing render if nothing changed |
| `GET /projects/:id/renders`, `GET /renders/:id` | Exports and their status |
| `GET /renders/:id/subtitles.srt`, `GET /renders/:id/subtitles.vtt` | Subtitles in time with a finished export. `?track_id=` limits them to one track |
| `GET /workflow_operations` | What a workflow step can do, and the facts a condition can use |
| `GET, POST /workspaces/:id/workflows`, `GET, PATCH, DELETE /workflows/:id` | Workflows |
| `GET, POST /projects/:id/workflow_runs`, `GET /workflow_runs/:id` | Runs of a workflow on a project. `POST` returns 202 |
| `POST /workflow_runs/:id/cancel`, `POST /workflow_runs/:id/retry` | Stop a run, or continue a failed one from the step that failed |
| `GET /workspaces/:id/approvals?status=pending` | What is waiting for a person, or was decided |
| `POST /approvals/:id/approve`, `POST /approvals/:id/reject` | Decide. Returns the workflow run |
| `GET /assets/:id` | Audio metadata and provenance |
| `GET /assets/:id/download` | Redirects to a signed URL valid for 5 minutes |
| `GET /projects/:id/revisions`, `GET /projects/:id/revisions/:number` | History. The second includes the snapshot |
| `GET /projects/:id/revisions/compare?from=1&to=2` | Differences down to segment fields |
| `POST /projects/:id/revisions/:number/restore` | Restore as a new revision |
| `GET /agent_models` | Language models the agent can use, the default first. Empty when there is no choice |
| `GET, POST /projects/:id/agent_sessions`, `GET /agent_sessions/:id` | Requests to the agent. `POST` returns 202 |
| `POST /agent_sessions/:id/approve`, `POST /agent_sessions/:id/reject` | Decide on a plan |

## Bodies

```json
{ "workspace": { "name": "North Studio" } }
{ "workspace": { "monthly_limit_micros": 25000000 } }
{ "membership": { "role": "viewer" } }
{ "invitation": { "email": "vera@example.com", "role": "editor" } }
{ "api_key": { "name": "Client portal", "role": "editor", "expires_on": "2027-06-30" } }
{ "webhook": { "url": "https://example.com/hooks", "events": ["render.succeeded"], "enabled": true } }
{ "speaker": { "name": "Ana", "description": null, "voices": [{ "provider": "mock", "voice_id": "mock-alto" }] } }
{ "voice": { "voice_id": "mock-bass" } }
{ "pronunciation": { "written": "Uceda", "spoken": "oo-theda" } }
{ "voice_preview": { "provider": "mock", "voice_id": "mock-bass", "text": "oo-theda" } }
{ "project": { "name": "Radio spot", "description": null } }
{ "track": { "name": "Voice" } }
{ "segment": { "text": "Welcome.", "speaker_id": "..." } }
{ "segment": { "asset_id": "...", "text": "Rain", "position": 1 } }
{ "script": { "position": 3, "lines": [{ "text": "Welcome.", "speaker_id": "..." }, { "text": "Come in." }] } }
{ "move": { "position": 2, "track_id": "..." } }
{ "generation": { "provider": "mock", "model": "mock-tts-1", "options": { "speed": 1.2 } } }
{ "agent_session": { "instruction": "Replace \"Sunday\" with \"Monday\"", "focus_segment_id": null, "model": "claude-sonnet-5-6" } }
```

All `generation` fields are optional. Without a `provider`, the first enabled one that has a voice for the speaker and accepts the request is used. A named provider is never replaced by another. `position` counts from 1, and a value past the end means the end. It is optional for a new segment and a script, which otherwise go at the end. If one line of a script is refused, none is added. `track_id` is optional and applies only to segments.

## API keys

A key works like a personal token, but only in the workspace it was made for, as `editor` or `viewer`. `expires_on` is the last day it works, in UTC, and is optional. A workspace can have 20 keys.

A key acts for the owner who made it, but cannot do what only the owner may: manage people, keys and the spending limit (`forbidden`). It also cannot create or join workspaces, or approve or reject anything (`person_required`), because those steps wait for a person on purpose.

Keep keys on a server. The API does not answer web pages from other addresses.

## Webhooks

AudioOS sends a `POST` to the webhook's `url` when one of its `events` happens. The address must be on the public internet and use https. A workspace can have 10 webhooks.

| Event | `data`, besides `id`, `workspace_id` and `status` |
| --- | --- |
| `generation.succeeded`, `generation.failed` | `segment_id`, `project_id`, `asset_id`, `error` |
| `render.succeeded`, `render.failed` | `project_id`, `revision`, `asset_id`, `error` |
| `workflow_run.awaiting_approval`, `.succeeded`, `.failed`, `.rejected`, `.cancelled` | `workflow_id`, `project_id`, `approval_id` while it waits |

```json
{ "type": "render.succeeded", "timestamp": "2026-12-30T13:40:00.000Z",
  "data": { "id": "...", "workspace_id": "...", "status": "succeeded", "project_id": "...", "revision": 12, "asset_id": "...", "error": null } }
```

Messages follow [Standard Webhooks](https://github.com/standard-webhooks/standard-webhooks). Check every one before trusting it:

- `webhook-signature` is `v1,` and the Base64 HMAC-SHA256 of `<webhook-id>.<webhook-timestamp>.<body>`. The key is the `secret` without `whsec_`, decoded from Base64.
- Refuse a `webhook-timestamp` (Unix seconds) that is more than 5 minutes away from now.
- `webhook-id` is the same when a message is sent again. Messages can arrive twice and in any order.

Answer with a 2xx status within 10 seconds, and do slow work afterwards. Otherwise the message is sent again after 10 seconds, 1, 5 and 30 minutes, and 2, 6 and 16 hours. Redirects count as failures. If the address accepts nothing in that time, or answers 410, `enabled` becomes false and `disabled_reason` is `failing` or `gone`. Set `enabled` to true to start again.

A delivery's `status` is `pending`, `succeeded` or `failed`, with `attempts`, `response_status`, `error` and `next_attempt_at`.

## Invitations

`POST /workspaces/:id/invitations` returns a `token` starting with `aoi_`. The studio's link is `/join#<token>`. It works once, for 7 days, and a new one for the same address replaces it.

`lookup` takes `{ "invitation": { "token": "..." } }` and returns `workspace_name`, `invited_by`, `email`, `role`, `expires_at` and `has_account`. `accept` returns `workspace_id` and `token`:

- Someone new also sends a `name`, and gets an account and an API `token`, shown only here.
- Someone with an account sends their own API token as usual, and `token` is null.

## Uploads

`POST /workspaces/:id/assets` is the only endpoint that takes a form (`multipart/form-data`) instead of JSON. `file` is required: WAV, MP3, FLAC, OGG or M4A, mono or stereo, up to 200 MB and one hour. `terms`, up to 500 characters, says under which licence the audio may be used, and is repeated in the `licensing` of every export that contains it.

It returns the asset. To hear it in a project, create a segment with its `asset_id`. Without a `text`, the segment is named after the file. Its `kind` is `audio`, while that of a text is `speech`. It has no speaker, and asking for speech is refused with `not_speech`. Everything else, such as effects, moving and restoring, works as for speech. Subtitles leave it out.

## Timing

All tracks start together, and the segments of a track follow each other. Two settings change that:

- `pause_before_ms` of a segment is the silence before it, from 0 to 3600000. `null` is the export's `gap_ms`, or none for the first segment of a track. On that first segment it says when the track starts: music that comes in after three seconds has a pause of 3000. Set it when you create or update the segment.
- `duck_db` of a track is how many decibels it is lowered while other tracks have sound, from 0 (never) to 40. For music under a voice, 12 is a good start. Only tracks at 0 lower others. The volume goes down during the 300 ms before a sound, comes back during the 600 ms after it, and stays down when two sounds are closer than 900 ms. It works on the mix and on separate tracks, not on separate segments.

```json
PATCH /segments/:id   { "segment": { "pause_before_ms": 800 } }
PATCH /tracks/:id     { "track": { "duck_db": 12 } }
```

Neither makes audio out of date.

## Effects

```json
{ "effects": [{ "type": "pitch", "params": { "semitones": -3 } }, { "type": "radio" }] }
```

The list replaces the previous one and is applied in order. Each type can appear once. Parameters left out take their default. An empty list removes all effects. A track's effects are applied to each of its segments, after the segment's own, and also to segments that are added or moved in later. A fade and a trim work only on a segment. A trim is always applied first: it leaves out the first `start_s` seconds and keeps `length_s`, or everything up to the end if that is 0. The generated audio is never changed, and effects do not make it out of date.

A segment's `playback` is what a listener should hear: `asset_id` and `duration_ms` of its audio after its own effects and its track's. Its `status` is `missing` (no audio yet), `processing`, `ready` or `failed` (with `error`). Poll the project or segment while it is `processing`. The segment's own `asset_id` is always the audio without effects.

## Renders

```json
{ "render": { "files": "mix", "format": "mp3", "gap_ms": 250, "loudness_lufs": -16, "revision": 12, "include_outdated": false } }
```

| Field | Default | Meaning |
| --- | --- | --- |
| `files` | `mix` | `mix` is one file. `tracks` and `segments` are a ZIP with a file for each |
| `format` | `wav` | `wav` (24 bit), `flac` or `mp3` (192 kbit/s). Always 48 kHz stereo |
| `gap_ms` | 250 | Silence between the segments of a track, up to 10000. A segment's own [pause](#timing) replaces it |
| `loudness_lufs` | null | Target loudness of the whole mix, from -31 to -9. Null keeps the levels. Peaks are always limited to -1 dBFS |
| `revision` | latest | The revision to export |
| `include_outdated` | false | Accept audio that no longer matches its text or speaker |

All tracks start together, and the segments of each track follow each other. Later edits do not affect a render. Poll `GET /renders/:id` until `status` is `succeeded`, then download `asset_id`. An export is limited to 2 hours and 2000 segments.

With `tracks`, every file is as long as the whole project, so all of them line up when placed at the same point in an editor. Each comes with its own SRT and VTT subtitles. With `segments`, the ZIP has a folder per track and a file per segment, without the gaps. Loudness is still measured on the mix, and every file gets the same change of volume. All files of a ZIP together are limited to 3 hours. The ZIP's asset has the `mime_type` `application/zip`. Its `codec`, `sample_rate` and `channels` describe the files inside, and `duration_ms` is the length of the project.

Subtitles contain what the audio says, on at most two lines of 42 characters. The start and end of each segment are exact. Inside a long segment, the times are estimated from the length of the text. `has_subtitles` is true once they are available, which is never the case for exports made before this feature.

## Generations

Send an `Idempotency-Key` header (at most 255 characters) so a repeated request is never paid for twice. A repeat returns the original generation with status 200. Reusing a key for a different request returns 409.

`status` moves from `queued` to `processing`, then to `succeeded` or `failed`. Poll `GET /generations/:id` until it finishes. `asset_id` is set on success and `error` on failure. During a retry, `error` holds the last temporary problem.

A segment reports `asset_id` for the audio in use and `latest_generation` (`id`, `status`, `error`) for the most recent attempt. They differ while a new take is running or after one fails.

Costs are in millionths of `cost_currency`, and null when they are unknown. For Google they are calculated from the list price, without deducting the free allowance.

## Pronunciations

A pronunciation belongs to a workspace, which can have 100. Wherever a segment's text has the word `written`, voices say `spoken`. Only whole words with the same capitals count, and if two entries fit, the longer one wins. It applies to speech generated from then on, and does not make existing audio `stale`. A generation keeps the segment's `text`, and has what the provider was asked to say in `spoken_text`, or null if that is the same. Subtitles use the written text. Characters are counted, and paid for, as they are said.

## Voice previews

Without a `text`, the voice says a sample in its language. A `text` can have up to 300 characters and is said as it is, without the workspace's pronunciations. Poll `GET /voice_previews/:id` until `status` is `succeeded`, then download `asset_id`, or `failed`, with `error`. A preview is paid speech: it counts towards the [spending limit](#spending-limit) and in the usage, with a null `project_id`. A workspace pays once for each voice and text, and asking again returns the same preview. Asking again after a failure tries again.

## Permissions

Workspaces and projects have `can_edit`, which is false when your role is `viewer`. Changes by viewers are refused with 403.

## Providers

Each model in `GET /providers` lists its `operations`, `options` and limits: `max_characters`, and `max_bytes` where the provider limits the size of the UTF-8 text. A voice's `language` is a BCP 47 tag, or null when the voice is not tied to one.

## Usage

`GET /workspaces/:id/usage` totals `calls`, `characters` and `cost_micros` in `rows`, one per project, provider, model and currency. Calls whose cost is unknown have their own row, with a null cost. `from` and `to` are inclusive dates in UTC, and default to the current month so far.

A call counts when the provider returned audio, even if that audio could not be used. Failed calls are not counted, although a provider might charge for some of them.

Requests to the assistant's language model are counted too, also when the answer could not be used. Their `characters` is null. The built-in `rules` planner is free and not counted.

## Spending limit

`monthly_limit_micros` is the most a workspace may spend per calendar month in UTC, in millionths of a US dollar. Null, the default, means no limit. Zero allows only free work. In `GET /workspaces/:id/usage`, `this_month` has `limit_micros`, `spent_micros` and `reserved_micros`, the most that work in progress can still cost.

Paid work that could pass the limit is refused with `spending_limit_reached` before it starts. Plans and workflow steps are checked as a whole. Work whose cost is not known in advance is refused with `cost_unknown` while there is a limit. Lowering the limit also stops speech that is still queued: it fails with `spending_limit_reached`. For an assistant request, the refusal is the session's `error`.

## Agent sessions

An agent session is one instruction and what came of it. `focus_segment_id` is the segment that "this" refers to. `model` is optional and one of `GET /agent_models`; another is refused with `unknown_model`. The model used is in `planner_version`. Poll `GET /agent_sessions/:id` while `status` is `planning`.

| Status | Meaning |
| --- | --- |
| `planning` | The planner is working |
| `answered` | Finished without changing anything. See `reply`, or `changes` for a comparison |
| `awaiting_approval` | `steps`, `estimate` and `changes` show what approving would do. The project is untouched |
| `applied` | Every step was applied, as revision `result_revision_number`, or null if only audio was requested. `generation_ids` lists the audio being made |
| `rejected` | A person turned the plan down |
| `outdated` | The project's content changed after the plan was made. Send the instruction again |
| `failed` | See `error` |

`changes` has the same shape as a revision comparison. In a preview, the IDs of added segments are provisional. Each step has a `summary` and, when a consequence is easy to miss, a `warning`. `estimate` has `generations`, `characters` and `cost_micros`, the expected price of the speech in millionths of a US dollar. It is null when the price is unknown. If the speech has become more expensive, approving returns 409 `price_increased` and applies nothing.

## Workflows

A workflow is a reusable list of steps for any project of its workspace. It holds operations only, never project content.

```json
{ "workflow": { "name": "Deliver radio spot", "description": null, "steps": [
  { "operation": "apply_effects", "params": { "effects": [{ "type": "compressor" }], "only": { "track": "Voice" } } },
  { "operation": "generate_speech", "condition": { "fact": "segments_to_generate", "is": "more_than", "value": 0 } },
  { "operation": "request_approval", "params": { "message": "Listen to the new takes" } },
  { "operation": "export", "params": { "format": "mp3", "loudness_lufs": -16 }, "retries": 2, "on_failure": "stop" }
] } }
```

| Operation | Params |
| --- | --- |
| `apply_effects` | `effects`, as in [Effects](#effects). Replaces effects of the same type and keeps the others. `only` |
| `generate_speech` | `provider`, `model` and `options`, as in a generation. `only`. Covers segments without up-to-date audio |
| `request_approval` | `message`, required |
| `export` | `files`, `format`, `gap_ms` and `loudness_lufs`, as in [Renders](#renders) |

`only` limits a step to a `track`, by name, a `speaker_id`, or both.

| Step field | Default | Meaning |
| --- | --- | --- |
| `condition` | null | Skip the step unless the `fact` is `more_than` or `at_most` the `value` |
| `on_failure` | `stop` | `stop` or `continue` with the next step |
| `retries` | 0 | Automatic retries, up to 3. Only for `export`, because speech can cost money on every attempt |

A workflow has 1 to 30 steps. The response shows every step with its defaults filled in. `version` increases when the steps change. `PATCH` replaces the whole list of steps and does not affect runs in progress.

### Runs

```json
{ "workflow_run": { "workflow_id": "..." } }
{ "approval": { "note": "Approved by the client" } }
```

Poll `GET /workflow_runs/:id` while `status` is `running`.

| Status | Meaning |
| --- | --- |
| `running` | Working, or waiting for audio or a file |
| `awaiting_approval` | `approval` says what a person must decide |
| `succeeded` | Every step ended. `failed_steps` counts those that failed with `on_failure` set to `continue` |
| `failed` | A step failed. See its `error`. Can be continued with `retry` |
| `rejected` | A person turned an approval down |
| `cancelled` | A person stopped it. Audio already requested still arrives |

Each entry in `steps` has its own `status`, `attempts`, `error` and `output`: `segments` for effects, `generation_ids` for speech, and `render_id`, `revision` and `asset_id` for an export.

An approval has a `kind`. `cost` comes before any speech is generated, with an `estimate` of `generations`, `characters` and `cost_micros`, which is null when the price is unknown. If the price has risen when someone approves, nothing is generated and the run holds a new approval. `review` comes from `request_approval`. If the project changed since the approval was requested, approving returns 409 `approval_outdated` and the run holds a new approval. A project has one active run at a time.

## Errors

```json
{ "error": { "code": "voice_mapping_missing", "message": "...", "request_id": "..." } }
```

| Status | Codes |
| --- | --- |
| 400 | `invalid_request` |
| 401 | `unauthorized` |
| 403 | `forbidden`, `person_required`, `invitation_for_someone_else` |
| 404 | `not_found`, also for records in workspaces you cannot access; `invitation_invalid` |
| 409 | `already_member`, `sign_in_required`, `idempotency_key_reused`, `plan_outdated`, `price_increased`, `not_awaiting_approval`, `approval_outdated`, `workflow_active`, `workflow_finished`, `workflow_not_failed`, `webhook_disabled` |
| 422 | `validation_failed` (with `details`), `speaker_not_found`, `segment_not_found`, `speaker_missing`, `voice_mapping_missing`, `track_not_found`, `generation_not_succeeded`, `unknown_provider`, `unknown_model`, `unknown_voice`, `not_speech`, `asset_not_found`, `invalid_audio`, `audio_too_long`, `file_too_large`, `unsupported_operation`, `invalid_options`, `text_too_long`, `invalid_effects`, `invalid_settings`, `nothing_to_render`, `subtitles_unavailable`, `audio_missing`, `audio_outdated`, `project_too_long`, `invalid_workflow`, `workflow_not_found`, `invalid_role`, `owner_required`, `spending_limit_reached`, `cost_unknown`, `too_many_api_keys`, `invalid_expiry`, `too_many_webhooks` |
| 429 | `rate_limited`, with a `Retry-After` header (per user or API key, and minute: 60 generation requests, 120 effect changes, 60 uploads, 20 exports, 20 agent requests, 20 workflow runs, 20 new invitations, 20 new keys, 20 new or tested webhooks, 20 messages sent again; per API key and minute: 600 requests in total; per address and minute: 20 invitation lookups and uses) |
