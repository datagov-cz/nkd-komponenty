#!/bin/bash
# Compute core.sha256 for every core template, see entrypoint/20-sync-core.sh.

set -euo pipefail

TEMPLATE_DIR="/opt/template"

# Compute directory hash.
# First hash every file in a directory and then hash the hashes.
hash_dir() {
  ( cd "$1" && find . -type f -print0 | LC_ALL=C sort -z | xargs -0 -r sha256sum ) | sha256sum | cut -d' ' -f1
}

# Iterate over templates and write their hash.
for TEMPLATE_DIRECTORY in "$TEMPLATE_DIR"/*/; do
    # Check if it's actually a directory
    if [ -d "$TEMPLATE_DIRECTORY" ]; then
        TEMPLATE_HASH_FILE="$TEMPLATE_DIRECTORY/core.sha256"
        #
        hash_dir "$TEMPLATE_DIRECTORY" > "$TEMPLATE_HASH_FILE"
    fi
done
