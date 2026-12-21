ARG BASE
FROM ${BASE}
COPY --chown=1001:1001 --chmod=755 openlist /opt/openlist/openlist
ARG RELEASE
ARG UPSTREAM
ARG REVISION
ARG BASE_NAME
ARG BASE_DIGEST
LABEL org.opencontainers.image.revision="$REVISION" \
      org.opencontainers.image.source="https://github.com/fjzhangZzzzzz/openlist-enhanced" \
      org.opencontainers.image.title="OpenList Enhanced" \
      org.opencontainers.image.version="$RELEASE" \
      org.opencontainers.image.base.name="$BASE_NAME" \
      org.opencontainers.image.base.digest="$BASE_DIGEST" \
      org.opencontainers.image.licenses="AGPL-3.0" \
      org.openlist.enhanced.upstream="$UPSTREAM"
RUN /entrypoint.sh version
