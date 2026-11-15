#!/bin/bash

# All configuration is required, see README.md.
: "${LP_ETL_FRONTEND_URL:?LP_ETL_FRONTEND_URL must be set}"
: "${LP_ETL_STORAGE_URL:?LP_ETL_STORAGE_URL must be set}"
: "${LP_ETL_STORAGE_REPOSITORY:?LP_ETL_STORAGE_REPOSITORY must be set}"
: "${LP_ETL_STORAGE_REPOSITORY_BRANCH:?LP_ETL_STORAGE_REPOSITORY_BRANCH must be set}"

# The crontab must be provided and define at least one job, see README.md.
CRONTAB=/etc/cron.d/lp-etl-crontab
if ! grep -qvE '^[[:space:]]*(#|$)' "$CRONTAB" 2>/dev/null; then
  echo "No job defined in $CRONTAB, provide your own crontab, see README.md." >&2
  exit 1
fi

# Initialize volumes.
su nkod /opt/orchestrator/initialize-volumes.sh

# Save LP_ETL_ environment variables to be used by cron jobs.
# Known limitation: the variables are appended on every start,
# so a restart that keeps the container filesystem (docker restart) adds duplicates.
# The later values win, and in K8S every start gets a fresh filesystem.
env | grep '^LP_ETL_' >> /etc/environment

# Cron job output is forwarded to the container log through this pipe.
# The pipe may already exist when the container filesystem is kept (docker restart).
if [ ! -p /run/orchestrator-log ]; then
  mkfifo -m 0620 /run/orchestrator-log
fi
chown root:nkod /run/orchestrator-log
# Open read-write, so the reader does not stop when a job closes the pipe.
cat <> /run/orchestrator-log &

# Run cron in the foreground.
cron -f &

# Stop both on "docker stop" or K8S termination.
trap 'kill $(jobs -p) 2>/dev/null; exit 0' TERM INT

# When cron or the log reader exits, exit too, so the container is restarted.
wait -n
exit 1
