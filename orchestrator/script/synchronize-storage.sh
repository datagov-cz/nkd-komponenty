#!/bin/bash
#
# Copy pipelines and templates from GitHub to LinkedPipes:ETL storage.
# Existing files are overwritten, files removed from the repository are kept.
#

set -e

echo "New synchronization run started: $(date)"

echo "Clone pipeline and templates definitions ..."

# Remove the temporary data on exit, also when a command fails.
WORK_DIR=$(mktemp -d)
trap 'rm -rf "$WORK_DIR"' EXIT

git clone --depth 1 --branch "$LP_ETL_STORAGE_REPOSITORY_BRANCH" "$LP_ETL_STORAGE_REPOSITORY" "$WORK_DIR"

echo "Move data to storage directory ..."
mkdir -p /data/lp-etl/storage/
cp -r "$WORK_DIR"/lp-etl/* /data/lp-etl/storage/

echo "Reload LinkedPipes ETL ..."
curl --fail-with-body -sS -X POST "$LP_ETL_STORAGE_URL/api/v1/management/reload"
