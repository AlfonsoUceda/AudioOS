# Tasks

## Next

- [ ] Export from the studio
- [ ] Reorder segments, edit and discard tracks
- [ ] Effect controls in the studio
- [ ] Timeline view
- [ ] Listen to earlier takes of a segment and choose one
- [ ] Change a speaker's voice from the studio

## Needs a decision from the product owner

- [ ] First real speech provider, its budget and API key
- [ ] Language model for the agent, its budget and API key

## Later

- [ ] Agent tool for export
- [ ] Hide editing controls from viewers
- [ ] Host the studio's production build, with CORS on the storage bucket
- [ ] Real sign-up, invitations and member management
- [ ] Effects on a whole track
- [ ] Usage records and cost reports
- [ ] Shared cache for rate limits
- [ ] Container image, Cloud Storage service, error tracking, OpenTelemetry
- [ ] Remove uploaded files that were never recorded as assets

## Done

- [x] Assistant panel in the studio
- [x] Agent tools for order, tracks and effects
- [x] Agent editing API: planner interface, domain tools, preview, approval, history
- [x] Export a revision to WAV, FLAC or MP3, in the backend and API
- [x] Non-destructive effects on segments, in the backend and API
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
