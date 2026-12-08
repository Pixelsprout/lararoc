# syntax=docker/dockerfile:1
# The laravel-rust app built on musl, as the lararoc binary is, so libc is not a difference.
FROM rust:1.99.1-alpine3.22 AS build
ARG LOCKED=--locked
RUN apk add --no-cache musl-dev
WORKDIR /src
COPY . .
# EXTRA_CA_FILE in build.sh adds a CA for a network that intercepts TLS.
RUN --mount=type=secret,id=extra_ca,required=false \
    --mount=type=cache,target=/usr/local/cargo/registry,id=cargo-registry-musl \
    --mount=type=cache,target=/usr/local/cargo/git,id=cargo-git-musl \
    if [ -s /run/secrets/extra_ca ]; then \
        cat /run/secrets/extra_ca >> /etc/ssl/certs/ca-certificates.crt; \
    fi && \
    cargo build --release $LOCKED && cp target/release/chirper-laravel-rust /chirper

FROM alpine:3.22
COPY --from=build /chirper /usr/local/bin/chirper
ENTRYPOINT ["chirper"]
CMD ["serve"]
