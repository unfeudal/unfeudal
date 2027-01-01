# syntax=docker/dockerfile:1
# Build context: the repository root (server/ depends on ../shared).
FROM dart:3.14.4@sha256:a13cce24105ed39b6d44637815dada6c8ac9e8cb977f91597a18c28ed6c7efd8 AS build
WORKDIR /src/server
COPY shared/pubspec.yaml /src/shared/
COPY server/pubspec.yaml server/pubspec.lock ./
RUN dart pub get
COPY shared /src/shared
COPY server ./
# `dart build cli`, not `dart compile exe`: sqlite3 ships its native library through a build hook.
RUN dart pub get --offline && dart build cli --target bin/server.dart -o /out

# Same Debian release as the dart image, so the binary finds the glibc it was linked against.
FROM debian:trixie-slim@sha256:faa19aad47c2bab02ff384beff2e98af8a452d6a089015a639b502e123d48979
ARG VERSION=dev
LABEL org.opencontainers.image.title="unfeudal-server" \
      org.opencontainers.image.version="${VERSION}" \
      org.opencontainers.image.source="https://github.com/unfeudal/unfeudal" \
      org.opencontainers.image.licenses="AGPL-3.0-or-later"
# ca-certificates follows the base image's security updates; a pinned version leaves the mirrors.
# hadolint ignore=DL3008
RUN apt-get update \
 && apt-get install -y --no-install-recommends ca-certificates \
 && rm -rf /var/lib/apt/lists/* \
 && useradd --system --uid 10001 --home-dir /data --shell /usr/sbin/nologin unfeudal \
 && mkdir -p /data && chown 10001 /data
COPY --from=build /out/bundle /opt/unfeudal
RUN ln -s /opt/unfeudal/bin/server /usr/local/bin/unfeudal-server
COPY server/LICENSE /usr/share/doc/unfeudal/LICENSE
USER 10001
VOLUME /data
EXPOSE 8080
HEALTHCHECK --interval=30s --timeout=5s --start-period=15s CMD ["unfeudal-server", "healthcheck"]
ENTRYPOINT ["unfeudal-server"]
