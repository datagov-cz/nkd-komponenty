#!/bin/sh
# Stop the container when required configuration is missing.
# Run by /docker-entrypoint.sh of the nginx image before the templates are processed.
# An empty AFD_ID would disable the Azure Front Door check, see front-door.conf.template.

missing=0
for name in AFD_ID DATA_PORTAL_DOMAIN_NAME OFN_PORTAL_DOMAIN_NAME RESOLVER; do
    eval "value=\${$name:-}"
    if [ -z "$value" ]; then
        echo "$0: required environment variable $name is not set" >&2
        missing=1
    fi
done

exit $missing
