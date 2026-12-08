# Build context: build/lararoc, which holds the static musl binary that scripts/build.sh makes.
FROM alpine:3.22
COPY chirper /usr/local/bin/chirper
ENTRYPOINT ["chirper"]
CMD ["serve"]
