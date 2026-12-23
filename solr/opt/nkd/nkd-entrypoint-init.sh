#!/bin/bash
#
#  Init-container entrypoint.
#
#  Writes /security/security.json with the users and permissions, then exits.
#  Intended to run as a Kubernetes initContainer before the main container
#  (nkd-entrypoint.sh). Only this container gets the passwords, the main
#  container sees their hashes.
#
#  Reader can query, writer can query and update documents. Only the health
#  check is public, administration is not available to any user.
#
#  https://solr.apache.org/guide/solr/latest/deployment-guide/basic-authentication-plugin.html
#  https://solr.apache.org/guide/solr/latest/deployment-guide/rule-based-authorization-plugin.html
#
set -Eeuo pipefail
umask 0077

SECURITY=/security/security.json

fail() {
    echo "nkd-init: ERROR $1" >&2
    exit 1
}

# Check variables with user name and password.
check_user() {
    local user="${!1:-}" password="${!2:-}"
    [ -n "$user" ] || fail "missing required environment variable '$1'"
    [ -n "$password" ] || fail "missing required environment variable '$2'"
    # The name is written to JSON and can not contain ":" because of the basic authentication.
    [[ "$user" =~ ^[A-Za-z0-9._-]+$ ]] \
        || fail "variable '$1' can contain only letters, digits, '.', '_' and '-'"
    # LP-ETL and Solr use different encoding for non-ASCII characters.
    if [[ "$password" == *[^[:ascii:]]* || "$password" == *[[:cntrl:]]* ]]
    then
        fail "variable '$2' can contain only printable ASCII characters"
    fi
    # Solr does not allow this.
    [ "$user" != "$password" ] || fail "variables '$1' and '$2' must differ"
}

# Print password in the Solr format: base64(sha256(sha256(salt + password))) base64(salt)
hash_password() {
    local salt hash
    salt=$(openssl rand -base64 32)
    hash=$({ base64 -d <<< "$salt"; printf '%s' "$1"; } \
        | openssl dgst -sha256 -binary | openssl dgst -sha256 -binary | base64)
    echo "$hash $salt"
}

check_user SOLR_READER_USER SOLR_READER_PASSWORD
check_user SOLR_WRITER_USER SOLR_WRITER_PASSWORD
[ "$SOLR_READER_USER" != "$SOLR_WRITER_USER" ] \
    || fail "variables 'SOLR_READER_USER' and 'SOLR_WRITER_USER' must differ"

reader_credentials=$(hash_password "$SOLR_READER_PASSWORD")
writer_credentials=$(hash_password "$SOLR_WRITER_PASSWORD")

# With "blockUnknown": true the health check would require a user.
# Anonymous access is denied by the permissions instead, "all" covers
# everything not listed before it. No user has the "admin" role.
#
# Write to a temporary file first, so there is never an incomplete file.
cat > "$SECURITY.tmp" <<JSON
{
  "authentication": {
    "class": "solr.BasicAuthPlugin",
    "blockUnknown": false,
    "credentials": {
      "$SOLR_READER_USER": "$reader_credentials",
      "$SOLR_WRITER_USER": "$writer_credentials"
    }
  },
  "authorization": {
    "class": "solr.RuleBasedAuthorizationPlugin",
    "permissions": [
      { "name": "health", "role": null },
      { "name": "read", "role": ["reader", "writer"] },
      { "name": "update", "role": "writer" },
      { "name": "all", "role": "admin" }
    ],
    "user-role": {
      "$SOLR_READER_USER": "reader",
      "$SOLR_WRITER_USER": "writer"
    }
  }
}
JSON
mv -f "$SECURITY.tmp" "$SECURITY"

echo "nkd-init: $SECURITY written"
