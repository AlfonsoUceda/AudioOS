# Deployment

How to run AudioOS on Google Cloud for a pilot, and what it costs. **Nothing has been deployed yet, and going online is on hold since 2026-12-30, by Alfonso's choice.** The container and its production settings are tested on every pull request. The deployment script has only been run against a stand-in for `gcloud`, so expect to adjust it the first time.

## Design

One image, built from the `Dockerfile` at the root, runs as three things:

| Part | Runs on | Command |
| --- | --- | --- |
| API and studio, on one address | Cloud Run service, scales to zero | `puma` (default) |
| Background jobs | Cloud Run worker pool, always one instance | `bin/jobs` |
| Database setup and migrations | Cloud Run job, once per release | `bin/rails db:prepare` |

Around them: Cloud SQL for the database, a private Cloud Storage bucket for audio, and Secret Manager for secrets. See [ADR-009](decisions/ADR-009-hosting.md) for the reasons.

## Monthly cost

| Item | Assumption | US$ per month |
| --- | --- | --- |
| Worker | 1 CPU and 2 GiB, always on, after the free tier | 31 |
| Database | `db-f1-micro`, 10 GB SSD, backups | 10 |
| API and studio | Pilot traffic, mostly within the free tier | 0 to 2 |
| Audio storage | 50 GB stored, 20 GB downloaded | 3.50 |
| Container images and secrets | | under 1 |
| **Total before speech** | | **about 47** |
| Speech | $30 per million characters after the first million each month | from 0 |

- This is the small setup. Its database has little memory, so it suits a demo better than customers. The next size, `db-g1-small`, adds about $18.
- Prices are list prices without tax, from Google's pages for [Cloud Run](https://cloud.google.com/run/pricing), [Cloud SQL](https://cloud.google.com/sql/pricing), [Cloud Storage](https://cloud.google.com/storage/pricing) and [Text-to-Speech](https://cloud.google.com/text-to-speech/pricing), as read on 2026-12-30. Some of those copies date from October. The database price is for Iowa, because the page did not show Madrid's. Confirm the total in Google's [pricing calculator](https://cloud.google.com/products/calculator).
- The script sets a budget alert. An alert warns, but does not stop spending.

## Limits to know

- **PostgreSQL 18, not 19.** Cloud SQL offers version 19 only [as a preview](https://cloud.google.com/blog/products/databases/postgresql-19-now-available-on-cloud-sql). The container check runs on version 18.
- **Long exports.** Files written on Cloud Run take up the instance's memory. An export needs about 1.4 GB per hour of each track, so with 2 GiB keep exports under roughly 30 minutes of tracks in total. Give the worker more memory for longer ones. [Ephemeral disks](https://docs.cloud.google.com/run/docs/configuring/workerpools/ephemeral-disk) would solve this, but are a preview.
- **Uploads.** Cloud Run [refuses requests over 32 MiB](https://cloud.google.com/run/quotas) over HTTP/1, so larger audio files will need to go straight to the bucket.
- **One web instance.** Rate limits are counted per process, so more instances would loosen them.
- **No error tracking or uptime alerts yet.** Logs go to Cloud Logging.

## Deploying

[`deploy/google-cloud`](../deploy/google-cloud) does all of it, for the first time and for every later release. The project's owner runs it in [Cloud Shell](https://shell.cloud.google.com), a terminal in the browser that is already signed in, so no key or password leaves Google:

```sh
curl -fsSL https://raw.githubusercontent.com/alfonsouceda/audioos/main/deploy/google-cloud -o deploy.sh && bash deploy.sh
```

It says what it will create and what it costs, and waits for a "yes". It is safe to run again: it continues where it stopped, keeps existing data, secrets and extra settings, and deploys what is on `main`. Use a Google Cloud project that holds nothing else.

It creates:

- the database, bucket, image repository and a budget alert
- a Google speech key that works only for Text-to-Speech, kept in Secret Manager
- an account for the app that can reach the database, its own bucket and its own secrets, and nothing else in the project
- the first user, and a token for signing in to the studio

The service is public so that browsers can reach the studio. The API still requires a token for everything except its health check.

Settings are optional environment variables, listed at the top of the script. For example, `DATABASE_TIER=db-g1-small` picks a larger database, but only when it is first created.

To go back, deploy an earlier image. Migrations are not undone, so each one must work with the previous release.

## Tokens

The first token is stored in Secret Manager. To see it again:

```sh
gcloud secrets versions access latest --secret=audioos-admin-token
```

Issue other people's tokens from Cloud Shell or your own computer through the [Cloud SQL Auth Proxy](https://docs.cloud.google.com/sql/docs/postgres/sql-proxy). A Cloud Run job would write the token to the logs.

```sh
cloud-sql-proxy $PROJECT:europe-southwest1:audioos --port=5434 &
cd backend
RAILS_ENV=production DB_HOST=127.0.0.1 DB_PORT=5434 SECRET_KEY_BASE=unused \
  DB_PASSWORD="$(gcloud secrets versions access latest --secret=audioos-db-password)" \
  EMAIL=them@studio.com bin/rails audioos:issue_token
```

## Checking the container

```sh
docker build -t audioos .
script/check-container
```

It starts the web server and a separate worker in production mode, on PostgreSQL 18, and generates audio with the mock provider.
