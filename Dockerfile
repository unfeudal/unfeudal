# syntax=docker/dockerfile:1
# Build context: the repository root (server/ depends on ../shared).
FROM dart:3.14.1@sha256:03af67a8d531455f8389a37a5cc58db468406d85e4cbb14d320aa4dabb030c70 AS build
WORKDIR /src/server
COPY shared/pubspec.yaml /src/shared/
COPY server/pubspec.yaml server/pubspec.lock ./
RUN dart pub get
COPY shared /src/shared
COPY server ./
# `dart build cli`, not `dart compile exe`: sqlite3 ships its native library through a build hook.
RUN dart pub get --offline && dart build cli --target bin/server.dart -o /out

# Same Debian release as the dart image, so the binary finds the glibc it was linked against.
FROM debian:trixie-slim@sha256:8aa5a7bf5a1955bddbe7d74fcdd0b91ab30e74362a8b73af672b0481b35b44a0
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
