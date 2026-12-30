# AudioOS

An AI-native audio production platform. Projects hold text, speakers, generated audio and revisions as one coherent, editable structure, so one line can change without redoing the whole recording.

The backend's first slice works: create a project, generate audio per segment, download it, compare and restore revisions. The only speech provider so far is an offline mock that makes tones, not speech. See [docs/STATUS.md](docs/STATUS.md).

## Start

You need Ruby 3.4.13, FFmpeg (for `ffprobe`) and PostgreSQL 16, or Docker for the database.

```sh
docker compose up -d
cd backend
bin/setup --skip-server
bin/dev
```

In a second terminal:

```sh
cd backend
export AUDIOOS_TOKEN=$(EMAIL=you@example.com NAME="Your name" bin/rails audioos:issue_token)
script/demo
```

## Documentation

- [Product](docs/PRODUCT.md)
- [Architecture](docs/ARCHITECTURE.md) and [decisions](docs/decisions)
- [Domain model](docs/DOMAIN_MODEL.md)
- [API](docs/API.md)
- [Development](docs/DEVELOPMENT.md)
- [Roadmap](docs/ROADMAP.md), [status](docs/STATUS.md) and [tasks](TASKS.md)
