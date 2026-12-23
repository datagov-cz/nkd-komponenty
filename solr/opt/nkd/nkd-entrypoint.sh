#!/bin/bash
#
#  Main container entrypoint, a wrapper for docker-entrypoint.sh.
#
#  The /security/security.json must already exist: it is created by the init
#  container (nkd-entrypoint-init.sh) running first. Without the file Solr
#  would start with no authentication, so this entrypoint fails fast.
#
#  Solr reads security.json only from its home directory, which is on the data
#  volume. We link it there on every start. The file itself never gets to the
#  data volume, so an old copy can not hide a missing init container.
#
set -Eeuo pipefail

SECURITY=/security/security.json
SOLR_DATA=/var/solr/data

if [ ! -s "$SECURITY" ] || [ ! -r "$SECURITY" ]
then
    echo "nkd: ERROR $SECURITY not found, empty or not readable." >&2
    echo "nkd: the file must be created by the nkd-entrypoint-init.sh init container first." >&2
    exit 1
fi

mkdir -p "$SOLR_DATA"
ln -sfn "$SECURITY" "$SOLR_DATA/security.json"

exec docker-entrypoint.sh "$@"
