# ADR-004: Revisions are full logical snapshots that reference audio

**Status:** accepted, 2026-12-30

## Context

Projects need history, comparison and restore, without copying audio on every change.

## Decision

- Tracks and segments hold the working state. Each change also writes a revision with a JSON snapshot of the whole logical state: names, order, text, speakers, and the IDs of the generation and asset in use.
- `Revisions::Commit` is the only path for changes. It locks the project, so revision numbers have no gaps and snapshots match the state.
- Restoring applies an old snapshot and records a new revision. History is never rewritten.
- Comparison matches tracks and segments by ID.

## Alternatives

- **Store only changes.** Smaller, but restoring means replaying history and every format change affects old data.
- **Immutable segment versions shared between revisions.** Avoids repeating unchanged text, at the cost of more tables and joins on every read.

## Consequences

- Simple, fast reads of any revision. Audio is never duplicated.
- Storage grows with project size times number of edits. By estimate, a 500-segment project with 300 bytes per segment adds about 150 KB per edit before compression. Move to shared segment versions if snapshots become a significant part of the database. The `version` field in snapshots allows that change.
- Edits to one project run one at a time.
- Immutability is enforced by the models, not by the database.
- Speaker names and voice mappings are not part of a snapshot, because speakers are shared across projects.
