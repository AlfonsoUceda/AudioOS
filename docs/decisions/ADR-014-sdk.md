# ADR-014: A small TypeScript SDK, written by hand

**Status:** accepted, 2026-12-30

## Decision

- `sdk/` holds a client without dependencies that needs only `fetch` and Web Crypto. It offers what an API key can do, and leaves out what only a person or an owner may do.
- Names and fields are the API's own. What the SDK adds is what each application would otherwise write itself: reading lists page by page, waiting for work, errors with codes, repeating safely, and checking webhooks.
- It repeats a request by itself only if doing so cannot create or pay for something twice. Every request for speech carries an idempotency key.
- It is marked `private`, so it cannot be published by accident. Publishing needs Alfonso's decision and a free package name.

## Why

- An integration should take minutes, and paying twice for speech after a lost connection is the mistake most likely to cost a customer money.
- The API is small enough to write by hand, and a hand-written client reads better than a generated one.

## Alternatives

- **Generate it from an OpenAPI description.** Better once there are several languages. The API has no such description yet.
- **Let the studio use the SDK.** It would remove a second set of types, but the studio also needs what keys cannot do. Worth doing when both change together often.

## Consequences

- A change in the API must be made in `sdk/src/types.ts` too. A browser-less test in `frontend/e2e/sdk.spec.ts` uses the SDK against the real backend and receives real webhooks, but does not compare every field.
