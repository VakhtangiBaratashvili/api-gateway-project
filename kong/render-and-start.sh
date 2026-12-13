#!/bin/sh
# Renders the declarative config with the API keys from the environment, then starts Kong.
set -eu
: "${SHOP_CLIENT_KEY:?SHOP_CLIENT_KEY is not set (see .env)}"
: "${RATELIMIT_TESTER_KEY:?RATELIMIT_TESTER_KEY is not set (see .env)}"
umask 077
sed -e "s/__SHOP_CLIENT_KEY__/${SHOP_CLIENT_KEY}/" \
    -e "s/__RATELIMIT_TESTER_KEY__/${RATELIMIT_TESTER_KEY}/" \
    /kong/kong.yml.template > /tmp/kong.yml
exec /docker-entrypoint.sh kong docker-start
