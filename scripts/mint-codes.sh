#!/usr/bin/env bash
# Run on the Pi. Prints free-premium codes to hand to friends. Each works once and never expires.
# Usage: ./mint-codes.sh 5
set -e
cd "$(dirname "$0")/../server"
set -a; . ./.env; set +a
curl -s -X POST http://127.0.0.1:8787/admin/codes \
  -H "x-admin-key: $ADMIN_KEY" -H "content-type: application/json" \
  -d "{\"count\": ${1:-1}}"
echo
