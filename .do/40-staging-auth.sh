#!/bin/sh
set -eu

if [ -z "${STAGE_HTPASSWD_B64:-}" ]; then
    echo 'STAGE_HTPASSWD_B64 is required to start staging.' >&2
    exit 1
fi

printf '%s' "$STAGE_HTPASSWD_B64" | base64 -d > /run/staging.htpasswd
if ! grep -Eq '^[^:[:space:]]+:\$2[aby]\$[0-9]{2}\$[./A-Za-z0-9]{53}$' /run/staging.htpasswd ||
   grep -Evq '^[^:[:space:]]+:\$2[aby]\$[0-9]{2}\$[./A-Za-z0-9]{53}$' /run/staging.htpasswd; then
    echo 'Staging requires an htpasswd file with bcrypt entries.' >&2
    exit 1
fi

chmod 644 /run/staging.htpasswd
