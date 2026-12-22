#!/bin/bash
#
#  Init-container entrypoint.
#
#  Ensures the database exists, then exits. Intended to run as a Kubernetes
#  initContainer before the main container (nkd-entrypoint.sh).
#
#  Creating the database runs the initdb.d scripts (fct VAD, fulltext index),
#  which need "." in DirsAllowed so the base entrypoint can load each script
#  from ./autoexec.isql. The image's creation ini (/opt/nkd/virtuoso.ini,
#  VIRTUOSO_INI_FILE) carries "." for exactly this. The main container applies
#  settings.ini, which omits ".", so the long-running server never has it.
#
#  Creating a database requires a running server (initdb runs inside one), so
#  this starts Virtuoso only long enough for the base entrypoint to create and
#  initialise the database, then shuts it down and exits.
#
set -Eeuo pipefail
umask 0077

INI=/database/virtuoso.ini
ISQL=/opt/virtuoso-opensource/bin/isql

if [ -f "$INI" ]
then
    echo "nkd-init: database already present, nothing to do"
    exit 0
fi

echo "nkd-init: no database found, creating it"

# Resolve the dba password (env, *_FILE, or the file the base entrypoint wrote)
# so we can verify initialisation and shut the server down cleanly.
pw="${DBA_PASSWORD:-}"
if [ -z "$pw" ] && [ -n "${DBA_PASSWORD_FILE:-}" ] && [ -r "${DBA_PASSWORD_FILE}" ]
then
    pw=$(cat "${DBA_PASSWORD_FILE}")
fi

# Start the base entrypoint in the background. It creates the database, runs
# the initdb.d scripts, then serves. We wait until it is initialised and shut
# it down.
/virtuoso-entrypoint.sh start &
svpid=$!

if [ -z "$pw" ] && [ -r /settings/dba_password ]
then
    pw=$(cat /settings/dba_password)
fi

if [ -z "$pw" ]
then
    echo "nkd-init: ERROR dba password not available, cannot drive initialisation" >&2
    kill -INT "$svpid" 2>/dev/null || true
    wait "$svpid" 2>/dev/null || true
    exit 1
fi

# Wait until the database is up and the init scripts have run (the fct VAD is
# installed and the /describe vhost exists). The base entrypoint runs the
# initdb scripts before it serves, so once this is true initialisation is done.
ready=0
for i in $(seq 1 150)
do
    if ! kill -0 "$svpid" 2>/dev/null
    then
        echo "nkd-init: ERROR server exited before initialisation finished" >&2
        wait "$svpid" 2>/dev/null || true
        exit 1
    fi
    if "$ISQL" 1111 dba "$pw" "EXEC=status();" >/dev/null 2>&1 \
       && [ "$("$ISQL" 1111 dba "$pw" "EXEC=select count(*) from DB.DBA.HTTP_PATH where HP_LPATH = '/describe';" 2>/dev/null | tr -dc '0-9')" != "0" ]
    then
        ready=1
        break
    fi
    sleep 2
done

if [ "$ready" != "1" ]
then
    echo "nkd-init: ERROR database did not finish initialising in time" >&2
    kill -INT "$svpid" 2>/dev/null || true
    wait "$svpid" 2>/dev/null || true
    exit 1
fi

echo "nkd-init: database initialised, shutting down"
"$ISQL" 1111 dba "$pw" "EXEC=checkpoint; shutdown();" >/dev/null 2>&1 || true
wait "$svpid" 2>/dev/null || true
echo "nkd-init: done"
exit 0
