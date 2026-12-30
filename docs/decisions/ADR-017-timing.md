# ADR-017: Pauses between segments, and tracks that go down under others

**Status:** accepted, 2026-12-30

## Context

A radio spot needs a pause for effect, music that starts later, and music that is quieter under the voice. AudioOS had one gap for a whole export. It should not become a complete audio workstation.

## Decision

- A segment can have a pause of its own before it. Without one, the export's gap applies. On the first segment of a track, the pause is when the track starts.
- A track can be lowered by a number of decibels while other tracks sound. Tracks that are lowered never lower others, so there is no question of which goes first.
- The volume follows where clips lie on the timeline, not how loud they are. Its speed is fixed: 300 ms down before a sound, 600 ms back up after it.
- Both are part of the project's content, so they are in revisions, and the assistant can set them.

## Alternatives

- **A start time for every segment.** Then a line that becomes longer after a new take would overlap the next one, and every later line would need to be moved. With pauses, the rest of the track follows by itself.
- **A compressor that listens to the voice (sidechain).** It reacts to loudness, so it pumps between words, starts late, and the browser's result would differ from FFmpeg's.
- **Volume curves drawn by hand.** They do everything, and turn the studio into the editor it should not be. Separate files can be finished in one.

## Consequences

- The studio's preview and the export must follow the same rule in two languages. A test on each side checks the same numbers.
- A clip that starts or ends with silence lowers the music during that silence too. Trimming it helps.
- Placing a sound at an exact word means adjusting its pause by ear, and doing that again if a line before it on the same track changes length.
