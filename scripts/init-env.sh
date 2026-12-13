#!/usr/bin/env bash
# Creates .env with random test API keys (only if it does not exist yet). .env is git-ignored.
set -euo pipefail
cd "$(dirname "$0")/.."
if [[ -f .env ]]; then
  echo ".env already exists, leaving it unchanged"
  exit 0
fi
gen() { od -An -tx1 -N24 /dev/urandom | tr -d ' \n'; }
umask 077
{
  echo "# Local test keys. Do not commit."
  echo "SHOP_CLIENT_KEY=$(gen)"
  echo "RATELIMIT_TESTER_KEY=$(gen)"
} > .env
echo "created .env with new test keys"
