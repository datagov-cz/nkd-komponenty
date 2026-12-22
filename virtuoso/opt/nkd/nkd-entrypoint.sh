#!/bin/bash
#
#  Main container entrypoint, a wrapper for /virtuoso-entrypoint.sh.
#
#  The database must already exist: it is created by the init container
#  (nkd-init-entrypoint.sh) running first. This entrypoint does not create a
#  database; if none is present it fails fast.
#
#  On every start it applies settings.ini and the VIRT_* variables, then
#  applies the startup SQL in /startup.d once the server is up,
#  and finally runs the server.
#
set -Eeuo pipefail

# Same as in the base entrypoint, keep virtuoso.ini private.
umask 0077

INI=/database/virtuoso.ini

if [ "${1:-start}" = "start" ] && [ ! -f "$INI" ]
then
    echo "nkd: ERROR $INI not found." >&2
    echo "nkd: the database must be created by the nkd-init-entrypoint.sh init container first." >&2
    exit 1
fi

if [ "${1:-start}" = "start" ] && [ -f "$INI" ]
then
    # The inifile silently ignores files it can not write.
    if [ -w "$INI" ]
    then
        echo "Applying settings.ini to virtuoso.ini"
        /opt/nkd/apply-settings.sh "$INI" /opt/nkd/settings.ini

        # Same as virtuoso_ini_from_env in the base entrypoint.
        echo "Applying VIRT_* variables to virtuoso.ini"
        printenv | { grep -i '^VIRT_' || true; } | while read -r a
        do
            setting=$(echo "$a" | cut -d'=' -f 1)
            value=$(echo "$a" | cut -d'=' -f 2-)
            section=$(echo "$setting" | cut -d'_' -f 2)
            key=$(echo "$setting" | cut -d'_' -f 3-)
            inifile -f "$INI" -s "$section" -k "$key" -v "$value"
        done
    else
        echo "warning: $INI is not writable, settings.ini and VIRT_* variables are NOT applied" >&2
    fi
fi

# Apply the /startup.d/ on every start.
# Runs in the background once the server is up; it never blocks startup and
# never stops the server; a failure is only logged).
if [ "${1:-start}" = "start" ]
then
    (
        set +e
        pw="${DBA_PASSWORD:-}"
        if [ -z "$pw" ] && [ -n "${DBA_PASSWORD_FILE:-}" ] && [ -r "${DBA_PASSWORD_FILE}" ]
        then
            pw=$(cat "${DBA_PASSWORD_FILE}")
        fi
        if [ -z "$pw" ]
        then
            echo "nkd: DBA_PASSWORD not available, skipping startup SQL" >&2
            exit 0
        fi
        isql=/opt/virtuoso-opensource/bin/isql
        ready=0
        for i in $(seq 1 90)
        do
            if "$isql" 1111 dba "$pw" "EXEC=status();" >/dev/null 2>&1
            then
                ready=1
                break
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
            if "$isql" 1111 dba "$pw" < "$f"
            then
                echo "nkd: applied startup SQL $(basename "$f")"
            else
                echo "nkd: ERROR startup SQL $(basename "$f") failed, see messages above" >&2
            fi
        done
    ) &
fi

exec /virtuoso-entrypoint.sh "$@"
