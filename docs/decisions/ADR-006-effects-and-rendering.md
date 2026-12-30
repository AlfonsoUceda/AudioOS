# ADR-006: Effects are data, and FFmpeg performs them and mixes the project

**Status:** accepted, 2026-12-30

## Decision

- A segment holds an ordered list of `{ type, params }`. The list is part of the project's state, so revisions store, compare and restore it.
- Effects come from a fixed catalogue with ranges in an editor's terms (decibels, semitones). FFmpeg filters are never exposed.
- The server applies them to a copy of the take and stores the result as a new asset. One result exists per source asset and list.
- A track also holds a list. Each of its segments is processed with its own effects followed by the track's, so one stored result, one preview and one export path serve both. Effects that depend on a beginning and an end, which today means fades, are for segments only.
- FFmpeg runs as a separate program, with no shell and only validated numbers in its filters. Speed and pitch use its Rubber Band filter with formants preserved, so a lower voice still sounds like a person.

- A render exports a revision, not the live project. It works from the original takes, in floating point, so quality is lost only once, in the final encoding.
- Loudness is set with one change of volume for the whole mix, plus a peak limiter. FFmpeg's `loudnorm` can switch to changing the volume over time, which alters a performance.
- Export refuses missing audio always, and outdated audio unless the client accepts it, so a wrong line cannot reach a customer unnoticed.
- Work continues in other editors through separate audio files and SRT or VTT subtitles, which every editor opens. Project formats such as AAF or Final Cut Pro XML would keep the arrangement too, but each program reads them differently. They wait until an agency asks for one.
- Separate tracks have the length of the mix and the same change of volume, so placed together they sound like the mix. Only the peak limiter, which works on each file, can make a difference.

## Alternatives

- **Preview in the browser with Web Audio, process on export.** Instant feedback, but two implementations that never sound quite the same. An agency must hear what it will deliver.
- **Process a track as one long file.** A compressor or noise reduction would then carry over from line to line, and a fade could span the track. But every edit would process the whole track again, and moving one line would discard the result.
- **An `effects` table.** The list is always read and replaced as a whole, so rows would add joins and ordering without a use.

## Consequences

- What plays in the studio is what gets delivered, at the cost of a short wait after each change.
- API clients and agents hear the same audio without a browser.
- Changing a track's effects processes all of its segments again, which takes longer on long tracks.
- A track's compressor and noise reduction start afresh on each line.
- Unused results accumulate. They can be deleted safely, because they can be made again from the source. `Assets::Cleanup` does so once it is switched on.
- Rubber Band and FFmpeg builds that include it are under the GPL. Running them on our servers as separate programs is the ordinary arrangement, but distributing them to customers would need a licence review.
