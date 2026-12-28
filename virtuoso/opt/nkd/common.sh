#
#  Shared by nkd-entrypoint-init.sh and nkd-entrypoint.sh, sourced by both.
#

DB_DIR=/database
INI="$DB_DIR/virtuoso.ini"
ISQL=/opt/virtuoso-opensource/bin/isql

# Exists from before the first database file is created until the new database
# is verified. While it exists, the database is unfinished.
INIT_MARKER="$DB_DIR/.nkd-init-in-progress"

# Salted hashes of the passwords last written to the database.
PASSWORD_RECORD="$DB_DIR/.nkd-passwords"

# Print the value of a variable, or the content of the file named by <name>_FILE.
read_secret() {
    local name="$1"
    local file_name="${1}_FILE"
    if [ -n "${!name:-}" ]
    then
        printf '%s' "${!name}"
    elif [ -n "${!file_name:-}" ]
    then
        cat "${!file_name}"
    fi
}

# Usage: isql_dba <password> [isql arguments...]
# The password must go through -P, as a plain argument isql takes one
# containing "=" for an option.
isql_dba() {
    local password="$1"
    shift
    "$ISQL" -H localhost -S 1111 -U dba -P "$password" "$@"
}
