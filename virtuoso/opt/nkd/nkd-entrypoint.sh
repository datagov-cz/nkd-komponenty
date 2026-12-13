#!/bin/bash
#
#  Wrapper for /virtuoso-entrypoint.sh.
#
#  The base entrypoint applies virtuoso.ini settings and VIRT_* variables
#  only when it creates the database. We apply them on every start, so
#  changes in the image or the deployment reach an existing database.
#
set -Eeuo pipefail

# Same as in the base entrypoint, keep virtuoso.ini private.
umask 0077

INI=/database/virtuoso.ini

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

exec /virtuoso-entrypoint.sh "$@"
