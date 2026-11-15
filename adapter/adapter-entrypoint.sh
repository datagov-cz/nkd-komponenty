#!/bin/bash

# All configuration is required, see README.md.
: "${MS_APPLICATION:?MS_APPLICATION must be set}"
: "${MS_TENANT:?MS_TENANT must be set}"
: "${MS_SECRET:?MS_SECRET must be set}"
: "${MS_SITE:?MS_SITE must be set}"
: "${MS_APPLICATIONS_LIST:?MS_APPLICATIONS_LIST must be set}"
: "${MS_APPLICATIONS_PATH:?MS_APPLICATIONS_PATH must be set}"
: "${MS_SUGGESTIONS_LIST:?MS_SUGGESTIONS_LIST must be set}"
: "${MS_ALLOWED_PUBLISHERS_LIST:?MS_ALLOWED_PUBLISHERS_LIST must be set}"
: "${ISDS_LOGIN:?ISDS_LOGIN must be set}"
: "${ISDS_PASSWORD:?ISDS_PASSWORD must be set}"
: "${ISDS_URL:?ISDS_URL must be set}"

# Initialize volumes.
su nkd /opt/adapter/initialize-volumes.sh

# Save environment variables used by the adapters to be used by cron jobs.
# Known limitation: the variables are appended on every start,
# so a restart that keeps the container filesystem (docker restart) adds duplicates.
# The later values win, and in K8S every start gets a fresh filesystem.
env | grep -E '^(MS_|ISDS_|JAVA_HOME=)' >> /etc/environment

# Run cron in the foreground.
cron -f &

# Stop cron on "docker stop" or K8S termination.
trap 'kill $(jobs -p) 2>/dev/null; exit 0' TERM INT

# When cron exits, exit too, so the container is restarted.
wait -n
exit 1
