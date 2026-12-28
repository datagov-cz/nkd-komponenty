#!/bin/bash
#
#  Main container entrypoint, a wrapper for /virtuoso-entrypoint.sh.
#
#  The database must already exist: it is created by the init container
#  (nkd-entrypoint-init.sh) running first. This entrypoint does not create a
#  database; if none is present, or its creation did not finish, it fails fast.
#
#  On every start it applies settings.ini and the VIRT_* variables, then
#  applies the startup SQL in /startup.d once the server is up,
#  and finally runs the server.
#
set -Eeuo pipefail

# Same as in the base entrypoint, keep virtuoso.ini private.
umask 0077

. /opt/nkd/common.sh

if [ "${1:-start}" = "start" ] && [ ! -f "$INI" ]
then
    echo "nkd: ERROR $INI not found." >&2
    echo "nkd: the database must be created by the nkd-entrypoint-init.sh init container first." >&2
    exit 1
fi

if [ "${1:-start}" = "start" ] && [ -f "$INIT_MARKER" ]
then
    echo "nkd: ERROR database initialisation did not finish, refusing to start." >&2
    echo "nkd: run the nkd-entrypoint-init.sh init container again, it starts over." >&2
    exit 1
fi

if [ "${1:-start}" = "start" ] && [ -f "$INI" ]
then
    # The inifile silently ignores files it can not write.
    if [ -w "$INI" ]
    then
        echo "nkd: Applying settings.ini to virtuoso.ini"
        /opt/nkd/apply-settings.sh "$INI" /opt/nkd/settings.ini

        # Same as virtuoso_ini_from_env in the base entrypoint.
        echo "nkd: Applying VIRT_* variables to virtuoso.ini"
        printenv | { grep -i '^VIRT_' || true; } | while read -r a
        do
            setting=$(echo "$a" | cut -d'=' -f 1)
            value=$(echo "$a" | cut -d'=' -f 2-)
            section=$(echo "$setting" | cut -d'_' -f 2)
            key=$(echo "$setting" | cut -d'_' -f 3-)
            inifile -f "$INI" -s "$section" -k "$key" -v "$value"
        done
    else
        echo "nkd: Warning $INI is not writable, settings.ini and VIRT_* variables are NOT applied" >&2
    fi
fi

# Apply the /startup.d/ on every start.
# Runs in the background once the server is up; it never blocks startup and
# never stops the server; a failure is only logged).
if [ "${1:-start}" = "start" ]
then
    (
        set +e
        pw=$(read_secret DBA_PASSWORD)
        if [ -z "$pw" ]
        then
            echo "nkd: DBA_PASSWORD not available, skipping startup SQL" >&2
            exit 0
        fi
        ready=0
        for i in $(seq 1 90)
        do
            if result=$(isql_dba "$pw" "EXEC=status();" 2>&1)
            then
                ready=1
                break
            elif [[ "$result" == *"Bad login"* ]]
            then
                # Do not retry, repeated failures lock out logins from this address.
                echo "nkd: ERROR DBA_PASSWORD does not match the database, startup SQL skipped." >&2
                echo "nkd: to set it, delete $PASSWORD_RECORD and restart the pod, the init container then writes the configured passwords." >&2
                exit 0
            fi
            sleep 2
        done
        if [ "$ready" != "1" ]
        then
            echo "nkd: ERROR startup SQL skipped, server did not become ready" >&2
            exit 0
        fi
        for f in /startup.d/*.sql
        do
            [ -e "$f" ] || continue
            if isql_dba "$pw" < "$f"
            then
                echo "nkd: applied startup SQL $(basename "$f")"
            else
                echo "nkd: ERROR startup SQL $(basename "$f") failed, see messages above" >&2
            fi
        done
    ) &
fi

exec /virtuoso-entrypoint.sh "$@"
