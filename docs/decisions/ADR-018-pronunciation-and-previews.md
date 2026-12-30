# ADR-018: Pronunciation by respelling, and previews as paid speech

**Status:** accepted, 2026-12-30

## Decision

- A workspace has a list of words and how they sound, written in ordinary letters: "Uceda" is said "oo-theda". AudioOS puts the second in place of the first in what it sends to the provider, and nowhere else.
- Only whole words with the same capitals are replaced, so SEAT the brand is not every seat.
- A new pronunciation does not make existing audio outdated, just as a new voice for a speaker does not. The studio offers to generate the lines that have the word again, because that costs money.
- A voice preview is a record of its own with its own cost, checked against the spending limit before it is queued. It is kept and reused, so hearing a voice twice is paid for once.
- Previews are not retried or repeated after a crash, because the provider may already have charged.

## Why not phonetic symbols

Google accepts the International Phonetic Alphabet, and it was tried on 2026-12-30 with the voice Aoede. The Spanish sounds of "Uceda" were accepted for Spanish and American English, and refused for British English. A refusal fails the whole line. Most people cannot write these symbols either. Respelling works with every provider and can be heard at once. Symbols can be added next to it if a studio asks.

## Alternatives

- **A pronunciation per segment or project.** The same brands come back in every spot for a client, so they would be entered again and again.
- **Recorded samples shipped with AudioOS.** Free to play, but they would have to be made again for each provider and language, and could not say a name.

## Consequences

- A respelling is approximate, and the same letters sound different in another language. If a workspace mixes languages often, entries need a language.
- `spoken_text` on a generation shows what was sent, so a take can be explained later.
