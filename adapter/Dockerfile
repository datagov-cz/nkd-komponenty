
FROM ghcr.io/datagov-cz/ms-adapter:2026-07-01-9336a32 AS ms-adapter

FROM ghcr.io/datagov-cz/isds-adapter:2026-09-21-b7685d0 AS isds-adapter

# The final image.
FROM eclipse-temurin:25-jre-noble

# Install cron.
RUN apt-get update \
  && apt-get install -y --no-install-recommends cron \
  && rm -rf /var/lib/apt/lists/*

# Create user we use to run the scripts.
ARG USER=5987
RUN groupadd --gid $USER "nkd" \
    && useradd --gid "nkd" --uid $USER "nkd" --create-home

# Copy ms-adapter.
COPY --from=ms-adapter --chown=nkd:nkd /opt/ms-adapter/ /opt/ms-adapter/

# Copy isds-adapter and configuration.
COPY --from=isds-adapter --chown=nkd:nkd /opt/isds-adapter/ /opt/isds-adapter/
COPY --chown=nkd:nkd ./isds-adapter/configuration.properties /opt/isds-adapter/
RUN mkdir /opt/isds-adapter/certificates \
  && chown -R nkd:nkd /opt/isds-adapter/certificates

# Create data directory and set access.
WORKDIR /data/
RUN mkdir log \
  && chown -R nkd:nkd /data

# Copy entrypoint.
COPY --chmod=0755 ./adapter-entrypoint.sh /

# Copy other script
WORKDIR /opt/adapter/
COPY ./script/* ./
RUN chown nkd:nkd *.sh && chmod 0744 *.sh

# Setup cron.
COPY crontab /etc/cron.d/adapter-cron-file
RUN chmod 0644 /etc/cron.d/adapter-cron-file

# Set starting location.
WORKDIR /

CMD ["/adapter-entrypoint.sh"]
