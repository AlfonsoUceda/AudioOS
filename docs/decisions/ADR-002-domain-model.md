# ADR-002: Segments, generations and assets are separate

**Status:** accepted, 2026-12-30

## Decision

- A **segment** is what should be said and by whom. A **generation** is one attempt at saying it. An **asset** is the resulting file.
- A generation copies its inputs (text, speaker, provider, model, voice, options) instead of reading them later.
- A segment points to the generation in use. Whether audio is stale is derived by comparing inputs, not stored in a flag.
- Speakers belong to the workspace, so a voice stays consistent across a client's projects.
- Tracks and segments are discarded, not deleted.
- Entities from later phases are not created in advance.

## Consequences

- Editing one sentence affects one segment, and all earlier takes stay available.
- "Regenerate only what changed" is a simple query.
- Discarded records and unused takes accumulate. A retention policy will be needed, and must respect the revisions that reference them.
