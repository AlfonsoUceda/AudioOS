# AudioOS

An AI-native audio production platform. Projects hold text, speakers, generated audio and revisions as one coherent, editable structure, so one line can change without redoing the whole recording.

The first version of the studio works: write a project line by line, generate and play each segment, change one line without redoing the rest, and go back to any earlier revision. Everything is also available through the API, so other applications can use it with a key, a TypeScript SDK and webhooks. Speech comes from Google's Chirp 3 HD voices. Without an API key, an offline mock makes tones instead. See [docs/STATUS.md](docs/STATUS.md).

## Start

You need Ruby 4.1, Node.js 26 (LTS), FFmpeg (for `ffprobe`) and PostgreSQL 19, or Docker for the database.

```sh
docker compose up -d
cd backend
bin/setup --skip-server
bin/dev
```

In a second terminal:

```sh
cd backend
EMAIL=you@example.com NAME="Your name" bin/rails audioos:issue_token
cd ../frontend
npm ci
npm run dev
```

Open http://localhost:5173 and sign in with the token that was printed.

## Documentation

- [Product](docs/PRODUCT.md)
- [Architecture](docs/ARCHITECTURE.md) and [decisions](docs/decisions)
- [Domain model](docs/DOMAIN_MODEL.md)
- [API](docs/API.md) and [TypeScript SDK](sdk/README.md)
- [Development](docs/DEVELOPMENT.md) and [deployment](docs/DEPLOYMENT.md)
- [Roadmap](docs/ROADMAP.md), [status](docs/STATUS.md) and [tasks](TASKS.md)
