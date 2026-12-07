#!/usr/bin/env bash
set -euo pipefail

image="$1"
response_headers="$(mktemp)"
container=''
trap 'rm -f "$response_headers"; if [[ -n "$container" ]]; then docker rm -f "$container" >/dev/null 2>&1 || true; fi' EXIT

if docker run --rm "$image" nginx -t; then
    echo 'Staging started without an authentication secret.' >&2
    exit 1
fi

# Bcrypt fixture for the smoke:preview login used only by this test.
htpasswd="$(printf '%s\n' 'smoke:$2y$05$oedOR2MEqtkOrVUO4vxgU.EVvNKcYFtwl2fzoWTWacc.RC9W6AyKm' | base64 | tr -d '\n')"
container="$(docker run --rm -d -e STAGE_HTPASSWD_B64="$htpasswd" -p 127.0.0.1::80 "$image")"
url="http://$(docker port "$container" 80/tcp)"
curl --silent --show-error --retry 10 --retry-connrefused --retry-delay 1 --output /dev/null "$url/"

for host in stage.mustachebash.com preview.ondigitalocean.app; do
    for path in / /san-diego /favicon.svg; do
        status="$(curl -sS -o /dev/null -D "$response_headers" -w '%{http_code}' -H "Host: $host" "$url$path")"
        if [[ "$status" != 401 ]]; then
            echo "Expected 401 for $host$path, got $status." >&2
            exit 1
        fi
        grep -iq '^X-Robots-Tag: noindex' "$response_headers"
    done

    body="$(curl -fsS -D "$response_headers" -H "Host: $host" -u smoke:preview "$url/san-diego")"
    grep -iq '^X-Robots-Tag: noindex' "$response_headers"
    grep -iq '^Cache-Control: private, no-store' "$response_headers"
    [[ "$body" == *'Purchases disabled on staging'* ]]
done

docker exec "$container" sh -ec '
    grep -Fql "https://api.mustachebash.com" /static/assets/*.js
    grep -Fql "/v1/event-settings/" /static/assets/*.js
    if grep -Fql "/v1/orders" /static/assets/*.js; then
        echo "The staging JavaScript still contains the order endpoint." >&2
        exit 1
    fi
'
echo 'Staging login, noindex headers, production API and purchase guards passed.'
