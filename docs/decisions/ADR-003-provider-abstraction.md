# ADR-003: Providers are adapters with declared capabilities

**Status:** accepted, 2026-12-30

## Decision

- Each provider is a class that declares its models, their operations, limits and options, and its voices. A registry maps names to enabled adapters.
- Requests are checked against those declarations before anything is queued or paid for.
- Adapters raise `TransientError` for failures worth repeating and `Error` for the rest. Retry policy lives in the domain, not in adapters.
- Speakers map to one voice per provider. Mapped voices are not assumed to sound alike.
- Only speech generation is in the interface. Voice conversion and transcription will be added with the first provider that needs them.
- Providers are configured in code and environment variables, not in a database table.

## Mock provider

`mock` renders one tone per word as a valid WAV file. It exercises the whole flow offline and at no cost. It is not evidence that any real provider works, and it is off by default in production.

## Consequences

- The interface has been shaped without a real provider, so expect adjustments when the first one arrives, especially for streaming and webhook-based results.
- Per-workspace credentials will need a database table and encryption.
