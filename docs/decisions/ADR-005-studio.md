# ADR-005: The studio is a separate React client of the public API

**Status:** accepted, 2026-12-30

## Decision

- React with TypeScript, built with Vite, in `frontend/`. It has no private endpoints: what the studio can do, an API client can do.
- TanStack Query for server data, Zustand for the little state that is purely local, React Router, and wavesurfer.js for waveforms.
- Plain CSS with variables. No component library yet.
- Biome for linting and formatting. Vitest for components and Playwright for the critical journey against the real backend.
- Polling while a generation runs, instead of a push channel.

## Why

- Using only the public API keeps it complete and honest before customers depend on it.
- Biome replaces two tools. The current typescript-eslint also does not support the TypeScript 7 release used here.
- Polling one project per second is simple and enough for the pilots.

## Consequences

- Polling should give way to server-sent events if many editors stay open at once.
- Playwright's version is pinned to match the browser in the development container.
