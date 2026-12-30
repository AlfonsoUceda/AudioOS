# Development

## Requirements

- Ruby 4.1.0 (`backend/.ruby-version`).
- Node.js 26, the current LTS line (`frontend/.node-version`).
- PostgreSQL 19. `docker compose up -d` starts one with the right credentials. A database volume created with version 16 will not open in 19: recreate it with `docker compose down -v`, which erases local data.
- FFmpeg with Rubber Band, as packaged by Debian and Ubuntu. Check with `ffmpeg -filters | grep rubberband`.

## Commands (in `backend/`)

| Command | Purpose |
| --- | --- |
| `bin/setup --skip-server` | Install gems and prepare the databases |
| `bin/dev` | Run the API and the job worker on port 3000 |
| `EMAIL=... NAME=... bin/rails audioos:issue_token` | Create a user if needed and print a new token |
| `AUDIOOS_TOKEN=... script/demo` | Run the whole flow against the server and save a WAV file |
| `bin/rails test` | Tests |
| `bin/rubocop -a` | Lint and format |
| `bin/ci` | Everything CI runs |

## Commands (in `frontend/`)

| Command | Purpose |
| --- | --- |
| `npm ci` | Install packages |
| `npm run dev` | Run the studio on port 5173, using the API on port 3000 |
| `npm test` | Component tests |
| `npm run e2e` | Browser test against a real backend and queue, in its own `audioos_e2e` database. Run `npx playwright install chromium` once first |
| `npm run format` | Lint and format |
| `npm run build` | Type check and build |

## Commands (in `sdk/`)

`npm ci`, `npm test`, `npm run format`, `npm run typecheck` and `npm run build`. The studio's `npm run e2e` also tries the SDK against a real backend.

## Environment variables

| Variable | Default | Purpose |
| --- | --- | --- |
| `DB_HOST`, `DB_PORT`, `DB_USER`, `DB_PASSWORD` | `localhost`, `5432`, `audioos`, `audioos` | Development and test database |
| `DB_NAME` | `audioos` | Production database. Development and test have fixed names |
| `DATABASE_URL` | none | Overrides the above |
| `SECRET_KEY_BASE` | none | Required in production |
| `AUDIO_CLEANUP` | off | `on` lets the nightly cleanup delete [unused audio](#cleaning-up-unused-audio) |
| `AUDIO_PROVIDERS` | `mock`, or none in production | Enabled providers, comma separated, in order of preference |
| `GOOGLE_TTS_API_KEY` | none | Required when `google` is enabled. Keep it out of the repository |
| `GOOGLE_TTS_LANGUAGES` | `en-US,en-GB,es-ES,es-US` | Languages whose Google voices are offered, comma separated |
| `AGENT_PLANNER` | `rules` | Planner that turns instructions into steps: `rules` or `claude`. `claude` costs money and sends the project's script to Anthropic |
| `ANTHROPIC_API_KEY` | none | Required by the `claude` planner. Never commit it |
| `ANTHROPIC_MODEL` | `claude-opus-5-6` | Default model of the `claude` planner. A request can choose another |
| `ACTIVE_STORAGE_SERVICE` | `local` | Storage service in production, from `config/storage.yml`. `google` also needs `GOOGLE_CLOUD_PROJECT` and `GCS_BUCKET` |
| `APP_HOSTS` | any | Host names production answers to, comma separated |
| `AUDIOOS_API` | `http://localhost:3000` | API used by the studio's development server |
| `SOLID_QUEUE_IN_PUMA` | set by `bin/dev` | Run the worker inside the web server |

## Conventions

- Business logic goes in an operation with a single `call`. Controllers and jobs only call operations.
- Change project content only inside `Revisions::Commit`.
- A job that names its own queue needs a worker for it in `config/queue.yml`.
- Refuse a request with `DomainError`. Its code is part of the API, so document it in `API.md`.
- When you change what the API returns, change `sdk/src/types.ts` too.
- Start every lookup in a controller from the user's workspaces, and add new routes to the isolation test in `test/requests/api_test.rb`.
- Tests never call a paid API. Test an adapter against `StubServer`. Use `ScriptedProvider` to simulate provider behaviour, and `OtherProvider` when a test needs two.
- Record decisions that are costly to reverse as an ADR.

## Adding an effect

Add it to `AudioProcessing::Effects::ALL` with its parameters and FFmpeg filters. Limit its `targets` to segments if it would sound wrong when a track repeats it on every line. The API and the studio read the catalogue from there. If you change how an existing effect sounds, increase `VERSION`.

## Members

To give an existing user a role in a workspace, from `backend/`:

```sh
EMAIL=them@studio.com WORKSPACE_ID=... ROLE=viewer bin/rails audioos:add_member
```

## Using Google voices

Enable the Text-to-Speech API in a Google Cloud project, create an API key restricted to it, and start the server with `AUDIO_PROVIDERS=google` and `GOOGLE_TTS_API_KEY`. `script/demo` then uses the first voice it offers. This costs $30 per million characters after Google's monthly free allowance.

## Adding a provider

Subclass `AudioProviders::Base`, declare models and voices, return a `Speech`, enforce network timeouts, and raise `TransientError` only for failures that are safe to repeat. Then add it to `AudioProviders::ADAPTERS`.

## Extending the agent

- **A tool:** subclass `AgentTools::Base`, call one domain operation, and add it to `AgentTools.all`. Look records up only through the `Run` it receives.
- **A planner:** subclass `AgentPlanners::Base`, return a `Plan`, enforce network timeouts, and raise `AgentPlanners::Error` for failures. Then add it to `AgentPlanners::ADAPTERS`. `AgentTools::Base#input_schema` gives the JSON Schema a language model needs. Tests use `ScriptedPlanner`.

## Adding a webhook event

Add its name to `WebhookEndpoint::EVENTS`, call `Webhooks::Publish` in the transaction that makes it happen, name it in the studio's `pages/webhooks.tsx`, and document it in `API.md`. In development, webhooks may use http and go to your own computer.

## Adding a workflow operation

Subclass `WorkflowOperations::Base` and add it to `WorkflowOperations.all`. `normalize` checks the params. `start` calls domain operations and returns an `Outcome`, without calling anything outside the database. If it can cost money, return `needs_approval` with the exact scope, implement `covered?`, and leave `repeatable?` false. Check the total with `Usage::Limit.check!`.

## Cleaning up unused audio

`Assets::Cleanup` deletes files that nothing uses and that can be made again. It is **off by default**. This lists what it would delete and deletes nothing:

```sh
bin/rails audioos:cleanup_preview
```

With `AUDIO_CLEANUP=on`, it runs every night at 3:00, server time. It deletes for good:

- audio with effects, if no segment plays it now and it was last requested over 30 days ago. Going back to those effects, or to an earlier revision, makes it again.
- exports that were last requested over 90 days ago, except each project's latest one and those delivered by a workflow. The same revision can be exported again.

It never deletes generated speech, including takes that are not in use.
