# ADR-016: A segment is speech or an uploaded file

**Status:** accepted, 2026-12-30

## Context

Every sound in a project had to be generated speech, so a radio spot with music could not be finished in AudioOS.

## Decision

- A segment either has a text and a speaker, or points to an uploaded asset. The database refuses both at once. An upload's `text` is only its name.
- Uploading a file and placing it are two requests, so one file can be used in several places and projects of a workspace.
- The original file is stored as it came, with measured metadata, who uploaded it and the licence they state. Nothing is converted, so effects and exports work from the original.
- Trimming is an effect. It is always applied first, so a fade ends where the audio ends.
- The file decides its type, not its name. FFmpeg may only use its readers for WAV, MP3, FLAC, OGG and MP4. Others, such as playlists, can make it open further files.
- Subtitles cover generated speech only, because AudioOS does not know what a recording says.

## Alternatives

- **Uploads as a kind of generation.** They have no provider, model, price or text, so most of a generation would be empty and every rule about cost would need an exception.
- **A separate clip entity next to segments.** Order, moving, effects, revisions and export would all exist twice.

## Consequences

- A project can mix human voices, music, sounds and generated speech.
- A human recording of a line is not yet a take of that line: it is a segment of its own.
- Files that nothing uses stay in storage. Deleting them needs a person's decision, because AudioOS cannot make them again.
- Browsers read most, not all, of what FFmpeg reads. AIFF is left out for that reason.
