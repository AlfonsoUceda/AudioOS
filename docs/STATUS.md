# Status

_Updated 2026-12-30_

**Current phase:** 1, Audio Project Engine.

## What works

- Workspaces with owner, editor and viewer roles, isolated from each other.
- Projects, tracks, segments and speakers with a voice per provider.
- Asynchronous speech generation with idempotency, retries, failure states and stalled-job recovery.
- Private audio assets with measured metadata, checksum and provenance, downloaded through expiring links.
- Immutable revisions: list, compare down to segment fields, and restore without regenerating.
- `script/demo` runs the whole flow against a live server with the real job queue.

## In progress

Nothing. The next task is at the top of [TASKS.md](../TASKS.md).

## Known issues and limits

- The mock provider produces tones, not speech. No real provider has been integrated or tested.
- There is no user interface, sign-up or invitation flow. Users and tokens are created from the command line, and members only from the console.
- Segments can only be added at the end of a track. Reordering, and editing or removing tracks, are missing.
- The rate limit counts per server process until a shared cache is configured.
- Every revision stores a full snapshot of the project's text. ADR-004 says when to revisit that.
- If the process dies between uploading a file and recording it, the unused file stays in storage.
- There is no container image, cloud storage configuration, error tracking or deployment.

## Decisions

- [ADR-001 Architecture](decisions/ADR-001-architecture.md)
- [ADR-002 Domain model](decisions/ADR-002-domain-model.md)
- [ADR-003 Provider abstraction](decisions/ADR-003-provider-abstraction.md)
- [ADR-004 Revisions](decisions/ADR-004-revisions.md)

## Next priorities

1. The studio's first screen: project, segment list, playback, per-segment regeneration.
2. A first real speech provider, once there is a choice and an API key.
3. Rendering a project to one file.

## Commands

From `backend/`: `bin/setup --skip-server`, `bin/dev`, `bin/rails test`, `bin/ci`. Details in [DEVELOPMENT.md](DEVELOPMENT.md).
