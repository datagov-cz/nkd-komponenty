#!/bin/bash
#
# Create a new execution of pipeline with given URL.
#

set -e

if [ "$#" -ne 1 ]; then
  echo "Usage: $0 {pipeline URL}" >&2
  exit 1
fi

echo "Creating an execution for pipeline '$1' ..."
# The pipeline URL is URL-encoded by curl.
curl --fail-with-body -sS -X POST --url-query "pipeline=$1" "$LP_ETL_FRONTEND_URL/api/v1/executions"
