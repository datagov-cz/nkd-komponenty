FROM ubuntu:26.10

RUN apt-get update \
 && apt-get -y --no-install-recommends install git curl ca-certificates cron \
 && rm -rf /var/lib/apt/lists/*

# Create user we use to run the scripts.
ARG USER=5987
RUN groupadd --gid $USER "nkod" \
    && useradd --gid "nkod" --uid $USER "nkod" --create-home

# Copy entrypoint.
COPY --chown=nkod:nkod --chmod=0744  ./orchestrator-entrypoint.sh /

# Copy other script
WORKDIR /opt/orchestrator
COPY --chown=nkod:nkod --chmod=0744 ./script/* ./

# Setup cron.
# The file is empty, provide your own using a volume or ConfigMap, see README.md.
RUN touch /etc/cron.d/lp-etl-crontab

WORKDIR /
CMD ["/orchestrator-entrypoint.sh"]
