# ADR-006: Effects are data on the segment, performed by FFmpeg on the server

**Status:** accepted, 2026-12-30

## Decision

- A segment holds an ordered list of `{ type, params }`. The list is part of the project's state, so revisions store, compare and restore it.
- Effects come from a fixed catalogue with ranges in an editor's terms (decibels, semitones). FFmpeg filters are never exposed.
- The server applies them to a copy of the take and stores the result as a new asset. One result exists per source asset and list.
- FFmpeg runs as a separate program, with no shell and only validated numbers in its filters. Speed and pitch use its Rubber Band filter with formants preserved, so a lower voice still sounds like a person.

## Alternatives

- **Preview in the browser with Web Audio, process on export.** Instant feedback, but two implementations that never sound quite the same. An agency must hear what it will deliver.
- **An `effects` table.** The list is always read and replaced as a whole, so rows would add joins and ordering without a use.

## Consequences

- What plays in the studio is what gets delivered, at the cost of a short wait after each change.
- API clients and agents hear the same audio without a browser.
- Unused results accumulate. They can be deleted safely, because they can be made again from the source.
- Rubber Band and FFmpeg builds that include it are under the GPL. Running them on our servers as separate programs is the ordinary arrangement, but distributing them to customers would need a licence review.
