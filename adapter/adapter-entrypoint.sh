#!/bin/sh

# Initialize volumes.
su nkd /opt/adapter/initialize-volumes.sh

# Save environment variables used by the adapters to be used by cron jobs.
# Known limitation: the variables are appended on every start,
# so a restart that keeps the container filesystem (docker restart) adds duplicates.
# The later values win, and in K8S every start gets a fresh filesystem.
env | grep -E '^(MS_|ISDS_|JAVA_HOME=)' >> /etc/environment

# Run cron in the foreground.
cron -f
