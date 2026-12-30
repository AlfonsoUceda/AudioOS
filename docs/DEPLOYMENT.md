# Deployment

How to run AudioOS on Google Cloud for a pilot, and what it costs. **Nothing has been deployed yet.** The container and its production settings are tested on every pull request. The Google Cloud commands below have not been run, so expect to adjust them the first time.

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
| Database | `db-g1-small`, 10 GB SSD, backups | 28 |
| API and studio | Pilot traffic, mostly within the free tier | 0 to 2 |
| Audio storage | 50 GB stored, 20 GB downloaded | 3.50 |
| Container images and secrets | | under 1 |
| **Total before speech** | | **about 65** |
| Speech | $30 per million characters after the first million each month | from 0 |

- The smallest database, `db-f1-micro`, saves about $18, for a total near $47. It has less memory, so it suits a demo better than customers.
- Prices are list prices without tax, from Google's pages for [Cloud Run](https://cloud.google.com/run/pricing), [Cloud SQL](https://cloud.google.com/sql/pricing), [Cloud Storage](https://cloud.google.com/storage/pricing) and [Text-to-Speech](https://cloud.google.com/text-to-speech/pricing), as read on 2026-12-30. Some of those copies date from October. The database price is for Iowa, because the page did not show Madrid's. Confirm the total in Google's [pricing calculator](https://cloud.google.com/products/calculator).
- Set a budget alert before creating anything. An alert warns, but does not stop spending.

## Limits to know

- **PostgreSQL 18, not 19.** Cloud SQL offers version 19 only [as a preview](https://cloud.google.com/blog/products/databases/postgresql-19-now-available-on-cloud-sql). The container check runs on version 18.
- **Long exports.** Files written on Cloud Run take up the instance's memory. An export needs about 1.4 GB per hour of each track, so with 2 GiB keep exports under roughly 30 minutes of tracks in total. Give the worker more memory for longer ones. [Ephemeral disks](https://docs.cloud.google.com/run/docs/configuring/workerpools/ephemeral-disk) would solve this, but are a preview.
- **One web instance.** Rate limits are counted per process, so more instances would loosen them.
- **No error tracking or uptime alerts yet.** Logs go to Cloud Logging.

## First deployment

Needs the owner's approval, because it creates paid resources. The region is Madrid.

```sh
export PROJECT=... REGION=europe-southwest1
export BUCKET=$PROJECT-audioos-audio
export ACCOUNT=audioos@$PROJECT.iam.gserviceaccount.com
export IMAGE=$REGION-docker.pkg.dev/$PROJECT/audioos/app:$(git rev-parse --short HEAD)
export DATABASE=$PROJECT:$REGION:audioos
gcloud config set project $PROJECT

gcloud services enable run.googleapis.com sqladmin.googleapis.com secretmanager.googleapis.com \
  artifactregistry.googleapis.com iamcredentials.googleapis.com texttospeech.googleapis.com
```

Create the resources:

```sh
gcloud artifacts repositories create audioos --repository-format=docker --location=$REGION
gcloud iam service-accounts create audioos

gcloud storage buckets create gs://$BUCKET --location=$REGION \
  --uniform-bucket-level-access --public-access-prevention

gcloud sql instances create audioos --database-version=POSTGRES_18 --edition=enterprise \
  --tier=db-g1-small --region=$REGION --storage-size=10 --backup --deletion-protection
gcloud sql databases create audioos --instance=audioos

openssl rand -hex 32 | tr -d '\n' | gcloud secrets create audioos-db-password --data-file=-
openssl rand -hex 64 | tr -d '\n' | gcloud secrets create audioos-secret-key-base --data-file=-
gcloud sql users create audioos --instance=audioos \
  --password="$(gcloud secrets versions access latest --secret=audioos-db-password)"
# Paste a Text-to-Speech API key restricted to that API, then press Ctrl+D twice.
gcloud secrets create audioos-google-tts-key --data-file=-
```

Let the app's account use them, and nothing else:

```sh
gcloud projects add-iam-policy-binding $PROJECT --member=serviceAccount:$ACCOUNT --role=roles/cloudsql.client
gcloud storage buckets add-iam-policy-binding gs://$BUCKET --member=serviceAccount:$ACCOUNT --role=roles/storage.objectUser
# Lets it sign the expiring download links.
gcloud iam service-accounts add-iam-policy-binding $ACCOUNT --member=serviceAccount:$ACCOUNT --role=roles/iam.serviceAccountTokenCreator
for secret in audioos-db-password audioos-secret-key-base audioos-google-tts-key; do
  gcloud secrets add-iam-policy-binding $secret --member=serviceAccount:$ACCOUNT --role=roles/secretmanager.secretAccessor
done
```

Then follow the release steps below. Afterwards, let the studio read audio from the bucket, using the address that the service was given:

```sh
export URL=$(gcloud run services describe audioos --region=$REGION --format='value(status.url)')
echo "[{\"origin\": [\"$URL\"], \"method\": [\"GET\"], \"maxAgeSeconds\": 3600}]" > /tmp/cors.json
gcloud storage buckets update gs://$BUCKET --cors-file=/tmp/cors.json
gcloud run services update audioos --region=$REGION --update-env-vars=APP_HOSTS=${URL#https://}
```

## Each release

```sh
docker build -t $IMAGE . && docker push $IMAGE

export SETTINGS="DB_HOST=/cloudsql/$DATABASE,ACTIVE_STORAGE_SERVICE=google,GOOGLE_CLOUD_PROJECT=$PROJECT,GCS_BUCKET=$BUCKET,AUDIO_PROVIDERS=google"
export SECRETS="DB_PASSWORD=audioos-db-password:latest,SECRET_KEY_BASE=audioos-secret-key-base:latest,GOOGLE_TTS_API_KEY=audioos-google-tts-key:latest"

gcloud run jobs deploy audioos-setup --image=$IMAGE --region=$REGION --service-account=$ACCOUNT \
  --set-cloudsql-instances=$DATABASE --update-env-vars="$SETTINGS" --update-secrets="$SECRETS" \
  --command=bin/rails --args=db:prepare --execute-now --wait

gcloud run worker-pools deploy audioos-worker --image=$IMAGE --region=$REGION --service-account=$ACCOUNT \
  --set-cloudsql-instances=$DATABASE --update-env-vars="$SETTINGS" --update-secrets="$SECRETS" \
  --command=bin/jobs --instances=1 --cpu=1 --memory=2Gi

gcloud run deploy audioos --image=$IMAGE --region=$REGION --service-account=$ACCOUNT \
  --set-cloudsql-instances=$DATABASE --update-env-vars="$SETTINGS" --update-secrets="$SECRETS" \
  --cpu=1 --memory=1Gi --min-instances=0 --max-instances=1 --allow-unauthenticated
```

The service is public so that browsers can reach the studio. The API still requires a token for everything except its health check.

To go back, deploy an earlier image. Migrations are not undone, so each one must work with the previous release.

## First user

Issue tokens from your own computer through the [Cloud SQL Auth Proxy](https://docs.cloud.google.com/sql/docs/postgres/sql-proxy). A Cloud Run job would write the token to the logs.

```sh
cloud-sql-proxy $DATABASE --port=5434 &
cd backend
RAILS_ENV=production DB_HOST=127.0.0.1 DB_PORT=5434 SECRET_KEY_BASE=unused \
  DB_PASSWORD="$(gcloud secrets versions access latest --secret=audioos-db-password)" \
  EMAIL=you@studio.com bin/rails audioos:issue_token
```

## Checking the container

```sh
docker build -t audioos .
script/check-container
```

It starts the web server and a separate worker in production mode, on PostgreSQL 18, and generates audio with the mock provider.
