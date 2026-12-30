# ADR-001: Rails modular monolith with a PostgreSQL-backed queue

**Status:** accepted, 2026-12-30

## Decision

- One Rails 8.1 API application in `backend/`, on PostgreSQL with UUID keys. The React studio will be a separate application in `frontend/`.
- Domain modules are namespaces under `app/operations`, not gems or engines.
- Solid Queue runs background jobs, in the primary database.
- Active Storage stores files on disk locally. It also has a Google Cloud Storage service for later.
- Minitest, RuboCop (Rails Omakase style), Brakeman and bundler-audit.

## Why

- The product needs transactions across projects, revisions and generations. A monolith gives them for free.
- With the queue in the same database, a generation and its job commit together. There is no lost job, no outbox to maintain and no Redis to run.
- Active Storage already covers private storage, signed URLs and Google Cloud.

## Consequences

- Job polling adds load to the primary database. If it becomes significant, move the queue out and add an outbox, or use Cloud Tasks as the brief suggests.
- Solid Queue needs an always-running worker. On Cloud Run that means an instance that is always on.
- Module boundaries depend on review, not on tooling.
- Assets reference Active Storage blobs directly instead of through attachments, because assets are immutable. Never run Active Storage's cleanup of unattached blobs: it would delete every asset's audio.
