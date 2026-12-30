# ADR-003: Providers are adapters with declared capabilities

**Status:** accepted, 2026-12-30

## Decision

- Each provider is a class that declares its models, their operations, limits and options, and its voices. A registry maps names to enabled adapters.
- Requests are checked against those declarations before anything is queued or paid for.
- Adapters raise `TransientError` for failures worth repeating and `Error` for the rest. Retry policy lives in the domain, not in adapters.
- Speakers map to one voice per provider. Mapped voices are not assumed to sound alike.
- When a request names no provider, the first enabled one that has a voice for the speaker and accepts the request is used. Preference is the order of `AUDIO_PROVIDERS`. Price does not affect the choice. A named provider is never replaced, and neither is the provider of a queued generation.
- Usage is recorded per provider call, not per finished generation, so audio that was paid for but not used still counts.
- Google Cloud Text-to-Speech with Chirp 3 HD voices is the first real provider, chosen by the product owner on 2026-12-30.
- Only speech generation is in the interface. Voice conversion and transcription will be added with the first provider that needs them.
- Providers are configured in code and environment variables, not in a database table.

## Mock provider

`mock` renders one tone per word as a valid WAV file. It exercises the whole flow offline and at no cost. It is not evidence that any real provider works, and it is off by default in production.

## Google provider

- `google` calls the REST API directly with an API key. One request type does not justify a client library. On Google Cloud, a service account would avoid a stored key, so revisit this before deploying.
- The catalogue is written in the adapter, because Google documents fixed voices and languages. `GOOGLE_TTS_LANGUAGES` limits it, since all combinations make over 1,500 voices.
- Cost is the list price per character, because the API does not report it.
- Text over 5,000 bytes is refused rather than split, because joining separately generated audio can be audible.

## Consequences

- The interface has been shaped without a real provider, so expect adjustments when the first one arrives, especially for streaming and webhook-based results.
- Per-workspace credentials will need a database table and encryption.
