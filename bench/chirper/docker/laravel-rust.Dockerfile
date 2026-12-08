# syntax=docker/dockerfile:1
# Build context: a copy of the upstream laravel-rust app. LOCKED is --locked for the app as
# published, and empty for the pin copy, whose lock file fetch.sh rewrote.
FROM rust:1.99.1-slim-bookworm AS build
ARG LOCKED=--locked
WORKDIR /src
COPY . .
# EXTRA_CA_FILE in build.sh adds a CA for a network that intercepts TLS.
RUN --mount=type=secret,id=extra_ca,required=false \
    --mount=type=cache,target=/usr/local/cargo/registry \
    --mount=type=cache,target=/usr/local/cargo/git \
    if [ -s /run/secrets/extra_ca ]; then \
        cp /run/secrets/extra_ca /usr/local/share/ca-certificates/extra.crt && update-ca-certificates >/dev/null; \
    fi && \
    cargo build --release $LOCKED && cp target/release/chirper-laravel-rust /chirper

FROM debian:bookworm-slim
RUN apt-get update && apt-get install -y --no-install-recommends ca-certificates && rm -rf /var/lib/apt/lists/*
COPY --from=build /chirper /usr/local/bin/chirper
ENTRYPOINT ["chirper"]
CMD ["serve"]
