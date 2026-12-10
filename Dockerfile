# syntax=docker/dockerfile:1
# Image runner: berisi skrip migrasi (go:embed) + runner Go. Dijalankan saat deploy sebelum rilis app.
#   docker run --rm -e DB_URL=... -e MIGRATOR_DB_USER=... -e MIGRATOR_DB_PASSWORD=... \
#     siakad-migrations:<versi> migrate
FROM golang:1.22-bookworm AS build
WORKDIR /workspace
COPY go.mod go.sum ./
RUN go mod download
COPY cmd cmd
COPY db db
COPY internal internal
RUN CGO_ENABLED=0 GOOS=linux go build -trimpath -ldflags="-s -w" -o siakad-migrations ./cmd/migrator

FROM debian:bookworm-slim
RUN apt-get update && apt-get install -y --no-install-recommends ca-certificates tzdata \
  && rm -rf /var/lib/apt/lists/* \
  && useradd --system --uid 10001 siakad
WORKDIR /app
COPY --from=build /workspace/siakad-migrations /app/siakad-migrations
USER siakad
ENTRYPOINT ["/app/siakad-migrations"]
CMD ["info"]
