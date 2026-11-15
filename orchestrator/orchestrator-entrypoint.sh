#!/bin/sh

# Initialize volumes.
su nkod /opt/orchestrator/initialize-volumes.sh

# Save LP_ETL_ environment variables to be used by cron jobs.
# Known limitation: the variables are appended on every start,
# so a restart that keeps the container filesystem (docker restart) adds duplicates.
# The later values win, and in K8S every start gets a fresh filesystem.
env | grep '^LP_ETL_' >> /etc/environment

# Run cron in the foreground.
cron -f
