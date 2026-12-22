# syntax=docker/dockerfile:1
# Image runner: skrip migrasi + runner Node. Dijalankan saat deploy sebelum rilis app.
#   docker run --rm -e DB_URL=... -e MIGRATOR_DB_USER=... -e MIGRATOR_DB_PASSWORD=... siakad-migrations:<versi> migrate
FROM node:22-bookworm-slim AS deps
WORKDIR /app
RUN corepack enable
COPY package.json pnpm-lock.yaml ./
RUN pnpm install --prod --frozen-lockfile

FROM node:22-bookworm-slim
RUN apt-get update && apt-get install -y --no-install-recommends tzdata \
  && rm -rf /var/lib/apt/lists/* \
  && useradd --system --uid 10001 siakad
WORKDIR /app
ENV NODE_ENV=production
COPY --from=deps /app/node_modules node_modules
COPY package.json ./
COPY src src
COPY db/migration db/migration
RUN printf '#!/bin/sh\nexec node /app/src/cli.ts "$@"\n' > /app/siakad-migrations && chmod 755 /app/siakad-migrations
USER siakad
ENTRYPOINT ["/app/siakad-migrations"]
CMD ["info"]
