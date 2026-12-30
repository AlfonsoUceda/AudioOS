# ADR-009: One container on Cloud Run, with the studio served by the API

**Status:** accepted, 2026-12-30. Alfonso chose the small setup, at about US$47 a month, then put going online on hold the same day. Nothing is deployed.

## Decision

- One image holds the API, the job worker and the built studio. Rails serves the studio's page and files from the same address as the API.
- The web part is a Cloud Run service that scales to zero. The worker is a Cloud Run worker pool with one instance that is always on.
- The database is Cloud SQL with PostgreSQL 18. Audio is in a private Cloud Storage bucket, reached by expiring signed links.
- The app runs as its own service account. No key file exists: download links are signed through Google's IAM API.
- The project's owner deploys by running one script in Google's Cloud Shell. No outside system, including the coding agent, holds a key to the Google Cloud account.
- Secrets are in Secret Manager. The Google speech key stays an API key for now, because that is the path that has been tried.

## Why

- One address means no cross-origin rules between studio and API, one release and one thing to roll back.
- Scaling the web part to zero saves about as much as the database costs. The worker cannot do that, because it polls the database for jobs (ADR-001).
- PostgreSQL 19 is a preview on Cloud SQL. Nothing in the app needs it.

## Alternatives

- **One small virtual machine** running everything would cost less, but backups, updates and recovery would be ours to do.
- **Static hosting for the studio** would be faster far from Madrid. It adds a load balancer and cross-origin rules, which a pilot does not need.
- **Deploying from GitHub Actions** would remove a manual step per release. It needs a standing permission from a public repository into the account, so it waits until releases are frequent.
- **Kubernetes** is ruled out by the brief for now.

## Consequences

- The studio's page has a strict content security policy, because an API token is kept in the browser tab. A new outside service in the studio must be added there.
- The first visit after a quiet period waits a few seconds for the web part to start.
- Large exports are limited by the worker's memory. See [DEPLOYMENT.md](../DEPLOYMENT.md).
- Local development uses PostgreSQL 19 and production 18, so the container check runs on 18 to catch differences.
