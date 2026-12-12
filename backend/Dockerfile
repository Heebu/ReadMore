# Production image for the ReadMore backend.
# Build from the repository root (the backend depends on packages/news_models):
#   docker build -f backend/Dockerfile -t readmore-backend .

FROM dart:stable AS build
WORKDIR /src
COPY packages/news_models packages/news_models
COPY backend backend
WORKDIR /src/backend
RUN dart pub get \
 && dart pub global activate dart_frog_cli \
 && dart pub global run dart_frog_cli:dart_frog build
# `dart compile exe` cannot bundle sqlite3's native library; `dart build cli`
# produces bin/server plus lib/libsqlite3.so.
WORKDIR /src/backend/build
RUN dart pub get && dart build cli -o /out

FROM debian:bookworm-slim
RUN apt-get update \
 && apt-get install -y --no-install-recommends ca-certificates \
 && rm -rf /var/lib/apt/lists/* \
 && useradd --system --uid 10001 readmore \
 && mkdir -p /data && chown readmore /data
COPY --from=build /out/bundle /app
USER readmore
ENV PORT=8080 \
    READMORE_DB_PATH=/data/readmore.db
VOLUME /data
EXPOSE 8080
# Liveness: GET /healthz
CMD ["/app/bin/server"]
