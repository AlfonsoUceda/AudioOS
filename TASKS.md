# Tasks

## Next

- [ ] Run workflows, with approval steps and retries (in progress)
- [ ] Workflows in the studio
- [ ] Generate real speech with the Google adapter, once there is a key
- [ ] Remove unused processed audio and old exports

## Needs a decision from the product owner

- [ ] API key and budget for Google Cloud Text-to-Speech
- [ ] Language model for the agent, its budget and API key

## Later

- [ ] Hide editing controls from viewers
- [ ] Host the studio's production build, with CORS on the storage bucket
- [ ] Real sign-up, invitations and member management
- [ ] Effects on a whole track
- [ ] Usage limits per workspace
- [ ] Shared cache for rate limits
- [ ] Container image, Cloud Storage service, error tracking, OpenTelemetry
- [ ] Remove uploaded files that were never recorded as assets

## Done

- [x] Workflow definitions with conditions and failure rules, in the API
- [x] Google Chirp 3 HD adapter, tested offline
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
