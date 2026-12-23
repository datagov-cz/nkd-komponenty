#!/bin/bash

# Disable changes of the core configuration using Config API.
# The configuration is part of the image, see 20-sync-core.sh.
# This is a second layer, the users have no access to the API, see nkd-entrypoint-init.sh.
export SOLR_OPTS="${SOLR_OPTS:-} -Ddisable.configEdit=true"
