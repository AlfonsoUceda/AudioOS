# Status

_Updated 2026-12-30_

**Current phase:** 6, Platform beta. Phases 1 to 5 work, but there is only one real speech provider.

## What works

- Workspaces with owner, editor and viewer roles, isolated from each other.
- Projects, tracks, segments and speakers with a voice per provider.
- Asynchronous speech generation with idempotency, retries, failure states and stalled-job recovery.
- Provider choice: one project can mix providers, and a request without a named provider goes to the first compatible one. Tested with two offline providers.
- Real speech with Google Chirp 3 HD voices. On 2026-12-30 a project with a Spanish and a British voice was generated, partly regenerated and exported through the running application.
- Usage and cost of every speech call and every request to the assistant's language model, reported per project and model in the API and the studio.
- An optional monthly spending limit per workspace, set by its owner. Speech, workflows and the assistant are refused before they could pass it.
- Pronunciation: write how a name sounds once, and every voice in the workspace says it that way, while the script and subtitles keep the real spelling.
- Hearing a voice before choosing it. Previews are paid for once and count towards the spending limit.
- Non-destructive effects per segment and, except trims and fades, per track: trim, gain, fade, speed, pitch, equalizer, compressor, noise reduction and radio. The original take is kept, and earlier results are reused.
- Uploaded music, sounds and recordings next to generated speech, with their licence, trimmed and with effects.
- Timing: a pause of its own before any segment, a later start for a track, and music that goes down while others sound. The studio's preview does the same as the export.
- Pasting a whole script: names in front of lines become speakers, and lines can be added anywhere in a track, in one step that can be restored.
- A complete 30-second spot was made in the studio on 2026-12-30: a pasted script with two British Google voices, music and a sound effect from files, pauses, and music 12 dB lower under the voices.
- Export of any revision to WAV, FLAC or MP3: tracks mixed, a gap between segments, optional loudness target. Also as a ZIP with a file per track or per segment, for work in another editor.
- Subtitles of an export as SRT or VTT, for the whole project or per track.
- Private audio assets with measured metadata, checksum and provenance, downloaded through expiring links.
- Immutable revisions: list, compare down to segment fields, and restore without regenerating.
- Invitations: a workspace's owner creates a link that lets one person join as editor or viewer, once and within 7 days. The owner also changes roles and removes people.
- API keys: a workspace's owner gives another application access to that workspace only, to edit or to read, and can revoke it.
- Webhooks: AudioOS tells another application when speech or an export ends, or a workflow waits or ends. Messages are signed, tried again for a day, and listed in the studio.
- A TypeScript SDK in `sdk/` for other applications: it reads lists, waits for work, repeats safely and checks webhooks. It is not published.
- A read-only studio for viewers: they can listen, compare versions and download exports.
- Studio: sign in with a token, manage projects and speakers, edit segments, generate one or all changed segments, see waveforms, choose an earlier take, preview and restore revisions, and change a speaker's voice.
- Arranging: move segments within and between tracks, and move, rename and remove tracks. A timeline shows all tracks and plays the project from any point.
- A studio laid out as a script with a colour per speaker, tools in tabs, and a timeline with waveforms and zoom, in light and dark. The line being spoken is highlighted during playback.
- Effects in the studio: add, adjust, reorder and remove them, and compare with the original. Export panel with format, gap, loudness and download.
- Agent editing, in the studio and the API: an instruction becomes a plan with a preview, and nothing changes until a person approves it. The assistant can also compare two revisions.
- One container image for the API, the worker and the studio, started and tried on every pull request.
- Workflows: reusable steps to apply effects, generate speech, ask for a review and export, with conditions, failure rules, retries and approval of costs. In the studio, a workspace has a page to build workflows and see what waits for approval, and a project has a panel to run them.
- `script/demo` runs the whole flow against a live server with the real job queue.

## Known issues and limits

- The mock provider produces tones, not speech. Real speech needs a Google API key.
- The agent understands a fixed set of English sentences, not free language, by default. The `claude` planner understands free language and is off until it is configured. It has had one short trial with the real API: rewriting, changing a speaker and translating a three-line project.
- People can join only through an invitation or the command line. AudioOS sends no email, so the owner passes the link on, and email addresses are not verified. A lost sign-in token can be replaced only from the command line.
- The studio's project preview loads every clip before it starts, so long projects take a while to begin. History shows the latest 100 revisions, and lists show 100 items.
- The spending limit uses list prices. It cannot see charges for calls that failed or timed out, or for a second answer when the language model's safety fallback steps in half-way. Set a limit in the provider's own account as well.
- The rate limit counts per server process until a shared cache is configured.
- Every revision stores a full snapshot of the project's text. ADR-004 says when to revisit that.
- If the process dies between uploading a file and recording it, the unused file stays in storage.
- Every distinct list of effects stores another audio file. A nightly [cleanup](DEVELOPMENT.md#cleaning-up-unused-audio) can remove unused ones, but it is off until Alfonso approves it.
- Exporting needs temporary disk: up to about 1.4 GB per hour and track, twice that for a track that goes down under others, and as much as 4 GB more for separate files.
- Subtitles leave out uploaded recordings, because AudioOS does not know what they say. Uploads that nothing uses stay in storage.
- Subtitle times inside a long segment are estimates. If tracks speak at the same time, the subtitles of the whole project overlap, which some editors refuse. Those per track do not. Separate files have not been opened in Premiere, DaVinci Resolve or Pro Tools.
- Nothing is deployed. Going online is on hold, by Alfonso's choice on 2026-12-30. [One script](DEPLOYMENT.md#deploying) is ready for later, but neither that script nor the Cloud Storage settings have run against Google Cloud. There is no error tracking.
- A pronunciation holds for all languages of a workspace, so a spelling that helps an English voice can spoil a Spanish one.
- Webhooks have only been tried with receivers on the same computer, never with a server on the internet.

## Decisions

- [ADR-001 Architecture](decisions/ADR-001-architecture.md)
- [ADR-002 Domain model](decisions/ADR-002-domain-model.md)
- [ADR-003 Provider abstraction](decisions/ADR-003-provider-abstraction.md)
- [ADR-004 Revisions](decisions/ADR-004-revisions.md)
- [ADR-005 Studio](decisions/ADR-005-studio.md)
- [ADR-006 Effects and rendering](decisions/ADR-006-effects-and-rendering.md)
- [ADR-007 Agent editing](decisions/ADR-007-agent-editing.md)
- [ADR-008 Workflows](decisions/ADR-008-workflows.md)
- [ADR-009 Hosting](decisions/ADR-009-hosting.md)
- [ADR-010 Invitations](decisions/ADR-010-invitations.md)
- [ADR-011 Spending limits](decisions/ADR-011-spending-limits.md)
- [ADR-012 API keys](decisions/ADR-012-api-keys.md)
- [ADR-013 Webhooks](decisions/ADR-013-webhooks.md)
- [ADR-014 SDK](decisions/ADR-014-sdk.md)
- [ADR-015 Interface](decisions/ADR-015-interface.md)
- [ADR-016 Uploaded audio](decisions/ADR-016-uploaded-audio.md)
- [ADR-017 Timing](decisions/ADR-017-timing.md)
- [ADR-018 Pronunciation and voice previews](decisions/ADR-018-pronunciation-and-previews.md)

## Next priorities

The tasks in progress. After them, everything left needs a decision from Alfonso, or is in the "Later" list of [TASKS.md](../TASKS.md).

## Commands

From `sdk/`: `npm ci`, `npm test`.

From `frontend/`: `npm ci`, `npm run dev`, `npm test`, `npm run e2e`.

From `backend/`: `bin/setup --skip-server`, `bin/dev`, `bin/rails test`, `bin/ci`. Details in [DEVELOPMENT.md](DEVELOPMENT.md).
