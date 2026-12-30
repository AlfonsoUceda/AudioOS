# Tasks

## Next

What a real radio spot still needs, as recommended on 2026-12-30:

- [ ] Choose the pause before each segment, start a track later, and lower music under the voice
- [ ] Paste a whole script, and insert lines anywhere

The items below wait for a decision or for a need.

## Needs a decision from the product owner

- [ ] Switch on the nightly cleanup with `AUDIO_CLEANUP=on`, after reading its preview
- [ ] First deployment to Google Cloud, with `deploy/google-cloud`. On hold since 2026-12-30: Alfonso does not want it online for now. Ask again before creating anything

## Later

- [ ] Publish the SDK, which needs a free package name and AudioOS online
- [ ] OpenAPI description, when an integration needs another language
- [ ] Export the arrangement itself, as AAF or Final Cut Pro XML, if an agency names its editor
- [ ] Start workflows on a schedule or an event, if agencies ask for it
- [ ] Open sign-up, verified email addresses and sign-in without a token. Needs a service that sends email
- [ ] Correct how a name is pronounced, hear a voice before choosing it
- [ ] Pass a workspace on to another owner
- [ ] Shared cache for rate limits
- [ ] Error tracking, uptime alerts and OpenTelemetry
- [ ] Remove uploaded files that were never recorded as assets

## Done

- [x] Upload music, sounds and recordings, and trim them
- [x] New interface: script layout, a colour per speaker, tools in tabs, timeline with waveforms, workspace navigation
- [x] Expected price when someone approves speech
- [x] Choice of language model for each request to the assistant
- [x] Claude planner, tried with the real API. Its recorded cost matched the Claude Console to the cent
- [x] TypeScript SDK, kept in the repository, tried against the real backend
- [x] Webhooks for speech, exports and workflows, in the API and studio
- [x] Export separate tracks and segments, and subtitles
- [x] API keys limited to one workspace, in the API and studio
- [x] Monthly spending limit per workspace, which also covers the assistant's language model
- [x] Invitations by link and member management, in the API and studio
- [x] Cleanup of unused processed audio and old exports, off by default, with a preview
- [x] Effects on a whole track
- [x] Container image, production settings, deployment guide and cost estimate
- [x] Workflows in the studio: editor, runs and approvals
- [x] Workflow runs with approvals, conditions, retries and recovery, in the API
- [x] Read-only studio for viewers
- [x] Workflow definitions with conditions and failure rules, in the API
- [x] Google Chirp 3 HD adapter, tried with real speech
- [x] Usage records and cost reports, in the API and studio
- [x] Automatic choice of a compatible provider
- [x] Assistant panel in the studio
- [x] Effects and export in the studio
- [x] Agent tools for order, tracks and effects
- [x] Agent editing API: planner interface, domain tools, preview, approval, history
- [x] Export a revision to WAV, FLAC or MP3, in the backend and API
- [x] Non-destructive effects on segments, in the backend and API
- [x] Timeline with whole-project preview
- [x] Move segments and tracks, rename and remove tracks, choose earlier takes, change a speaker's voice
- [x] Studio: sign-in, project list, segment editor, waveforms, playback, history with preview and restore
- [x] Browser test of the studio against the real backend
- [x] Repository structure, documentation, linting, security checks and CI
- [x] Workspaces, memberships, API tokens
- [x] Projects, tracks, segments, speakers and voice mappings
- [x] Immutable revisions with compare and restore
- [x] Provider adapter interface, capability checks and mock provider
- [x] Asynchronous generation with idempotency, retries and stall recovery
- [x] Assets with metadata, provenance and signed downloads
- [x] API v1 and an end-to-end demo script
