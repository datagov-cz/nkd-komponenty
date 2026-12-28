#!/bin/bash
#
#  Init-container entrypoint.
#
#  Ensures the database exists and uses the configured passwords, then exits.
#  Intended to run as a Kubernetes initContainer before the main container
#  (nkd-entrypoint.sh).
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
#  An interrupted creation leaves INIT_MARKER behind. The main container then
#  refuses to start, and the next run of this script starts over.
#
set -Eeuo pipefail
umask 0077

. /opt/nkd/common.sh

# Everything a database creation writes to DB_DIR.
DB_FILES="virtuoso.ini virtuoso.db virtuoso-temp.db virtuoso.trx virtuoso.pxa
    virtuoso.lck virtuoso.log virtuoso.crt virtuoso.key autoexec.isql"

PASSWORD_INI="$DB_DIR/.nkd-passwords.ini"

dba_password=$(read_secret DBA_PASSWORD)
dav_password=$(read_secret DAV_PASSWORD)

# Usage: query <sql>, prints only the result.
query() {
    isql_dba "$dba_password" BANNER=OFF VERBOSE=OFF PROMPT=OFF "EXEC=$1" 2>&1
}

# Usage: is_recorded <user> <password>
is_recorded() {
    local recorded salt
    recorded=$(sed -n "s/^$1 //p" "$PASSWORD_RECORD" 2>/dev/null) || return 1
    [ -n "$recorded" ] || return 1
    salt=$(printf '%s' "$recorded" | cut -d'$' -f3)
    [ "$(printf '%s\n' "$2" | openssl passwd -6 -salt "$salt" -stdin)" = "$recorded" ]
}

# A user without a configured password gets no line.
record_passwords() {
    {
        printf 'dba %s\n' "$(printf '%s\n' "$dba_password" | openssl passwd -6 -stdin)"
        if [ -n "$dav_password" ]
        then
            printf 'dav %s\n' "$(printf '%s\n' "$dav_password" | openssl passwd -6 -stdin)"
        fi
    } > "$PASSWORD_RECORD.tmp"
    mv "$PASSWORD_RECORD.tmp" "$PASSWORD_RECORD"
}

# Print the SQL that sets a password and logs whether it was stored.
# Base64 keeps special characters away from the SQL parser.
password_sql() {
    local value
    value="cast (decode_base64 ('$(printf '%s' "$2" | base64 -w0)') as varchar)"
    echo "USER_SET_PASSWORD ('$1', $value);"
    echo "log_message (sprintf ('nkd: password set for $1: %d', (select count (*) from DB.DBA.SYS_USERS where U_NAME = '$1' and U_PASSWORD = pwd_magic_calc ('$1', $value))));"
}

cleanup_password_files() {
    rm -f "${DB_DIR:?}/autoexec.isql" "${PASSWORD_INI:?}"
}

# Virtuoso runs ./autoexec.isql as dba without a login, so the old password is
# not needed. The +pwdold/+pwddba/+pwddav options are not used: they report
# success for a wrong old password and do not change dav in an existing database.
sync_passwords() {
    local log
    if [ -z "$dba_password" ]
    then
        echo "nkd-init: warning: DBA_PASSWORD not set, database passwords left as they are" >&2
        return
    fi
    if is_recorded dba "$dba_password" \
        && { [ -z "$dav_password" ] || is_recorded dav "$dav_password"; }
    then
        echo "nkd-init: database passwords are up to date"
        return
    fi

    echo "nkd-init: setting database passwords"
    trap cleanup_password_files EXIT
    cleanup_password_files
    # Reading autoexec.isql needs "." in DirsAllowed, see the header.
    cp "$INI" "$PASSWORD_INI"
    chmod 600 "$PASSWORD_INI"
    inifile -f "$PASSWORD_INI" -s Parameters -k DirsAllowed -v "."
    {
        password_sql dba "$dba_password"
        if [ -n "$dav_password" ]
        then
            password_sql dav "$dav_password"
        fi
    } > "$DB_DIR/autoexec.isql"

    if ! log=$(cd "$DB_DIR" && "$VIRTUOSO_HOME/bin/virtuoso-t" -f \
        +configfile "$PASSWORD_INI" +checkpoint-only 2>&1)
    then
        printf '%s\n' "$log" >&2
        echo "nkd-init: ERROR Virtuoso failed while setting the passwords" >&2
        exit 1
    fi
    cleanup_password_files

    if [[ "$log" != *"nkd: password set for dba: 1"* ]] \
        || { [ -n "$dav_password" ] && [[ "$log" != *"nkd: password set for dav: 1"* ]]; }
    then
        printf '%s\n' "$log" >&2
        echo "nkd-init: ERROR database passwords were not set" >&2
        exit 1
    fi
    record_passwords
    echo "nkd-init: database passwords set"
}

# The marker lists files that were there before the creation, they are kept.
remove_unfinished_database() {
    local name
    for name in $DB_FILES
    do
        if ! grep -qxF "$name" "$INIT_MARKER"
        then
            rm -f "${DB_DIR:?}/${name:?}"
        fi
    done
}

start_marker() {
    local name
    for name in $DB_FILES
    do
        if [ -e "$DB_DIR/$name" ]
        then
            echo "$name"
        fi
    done > "$INIT_MARKER.tmp"
    mv "$INIT_MARKER.tmp" "$INIT_MARKER"
    # The marker must reach the disk before the database does.
    sync
}

fail_creation() {
    echo "nkd-init: ERROR $1" >&2
    echo "nkd-init: the unfinished database will be removed on the next start" >&2
    kill -INT "$svpid" 2>/dev/null || true
    wait "$svpid" 2>/dev/null || true
    exit 1
}

create_database() {
    local ready=0 result i
    # Start the base entrypoint in the background. It creates the database,
    # runs the initdb.d scripts, sets the passwords, then serves.
    /virtuoso-entrypoint.sh start &
    svpid=$!

    # The passwords are set last, so a login means all the steps have run.
    for i in $(seq 1 300)
    do
        if ! kill -0 "$svpid" 2>/dev/null
        then
            fail_creation "server exited before initialisation finished"
        fi
        if result=$(query "status();")
        then
            ready=1
            break
        elif [[ "$result" == *"Bad login"* ]]
        then
            fail_creation "the new database does not accept DBA_PASSWORD"
        fi
        sleep 1
    done
    [ "$ready" = "1" ] || fail_creation "database did not finish initialising in time"

    # The base entrypoint only logs a failed initdb.d script, check the results.
    result=$(query "select count (distinct HP_LPATH) from DB.DBA.HTTP_PATH where HP_LPATH in ('/fct', '/describe');") || true
    [ "$(printf '%s' "$result" | tr -d '[:space:]')" = "2" ] \
        || fail_creation "/fct and /describe are missing: $result"
    # A database has the rule 'ALL' by default, 'All' is from initdb.d.
    result=$(query "select count (*) from DB.DBA.RDF_OBJ_FT_RULES where ROFR_REASON = 'All';") || true
    [ "$(printf '%s' "$result" | tr -d '[:space:]')" = "1" ] \
        || fail_creation "the fulltext index rule is missing: $result"

    echo "nkd-init: database initialised, shutting down"
    query "checkpoint; shutdown();" >/dev/null || true
    wait "$svpid" || fail_creation "server did not shut down cleanly"
    record_passwords
    sync
    rm -f "${INIT_MARKER:?}"
}

if [ -f "$INIT_MARKER" ]
then
    echo "nkd-init: previous initialisation was interrupted, removing the unfinished database"
    remove_unfinished_database
elif [ -f "$INI" ]
then
    echo "nkd-init: database already present"
    sync_passwords
    exit 0
elif [ -f "$DB_DIR/virtuoso.db" ]
then
    echo "nkd-init: ERROR $DB_DIR/virtuoso.db exists without virtuoso.ini, refusing to initialise over it" >&2
    exit 1
fi

if [ -z "$dba_password" ]
then
    echo "nkd-init: ERROR DBA_PASSWORD is required to create the database" >&2
    exit 1
fi

echo "nkd-init: no database found, creating it"
# After an interruption keep the original marker with its list of files.
[ -f "$INIT_MARKER" ] || start_marker
create_database
echo "nkd-init: done"
