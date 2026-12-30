# One image for the API, the job worker and the studio. The command decides which process runs:
#   web     bundle exec puma (default), which also serves the studio
#   worker  bin/jobs
#   setup   bin/rails db:prepare
FROM node:26-slim AS studio
WORKDIR /studio
COPY frontend/package.json frontend/package-lock.json ./
RUN npm ci
COPY frontend/ ./
RUN npm run build

FROM ruby:4.1.0-slim AS base
WORKDIR /app
ENV RAILS_ENV=production BUNDLE_DEPLOYMENT=1 BUNDLE_WITHOUT=development:test BUNDLE_PATH=/usr/local/bundle
RUN apt-get update \
  && apt-get install --no-install-recommends -y ffmpeg libpq5 \
  && rm -rf /var/lib/apt/lists/*

FROM base AS gems
RUN apt-get update && apt-get install --no-install-recommends -y build-essential libpq-dev libyaml-dev pkg-config
COPY backend/Gemfile backend/Gemfile.lock backend/.ruby-version ./
RUN bundle install && rm -rf "$BUNDLE_PATH"/ruby/*/cache

FROM base
COPY --from=gems /usr/local/bundle /usr/local/bundle
COPY backend/ ./
COPY --from=studio /studio/dist/assets public/assets
# Kept out of public/, whose files are cached for a year.
COPY --from=studio /studio/dist/index.html studio/index.html
RUN useradd --system --create-home app && mkdir -p log tmp storage && chown -R app log tmp storage
USER app
EXPOSE 3000
CMD ["bundle", "exec", "puma", "-C", "config/puma.rb"]
