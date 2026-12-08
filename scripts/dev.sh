#!/usr/bin/env bash
# Starts the server and a temporary Cloudflare tunnel. Copy the printed https address into the app.
set -e
cd "$(dirname "$0")/../server"
[ -d node_modules ] || npm install
node server.js &
SERVER=$!
trap 'kill $SERVER' EXIT
cloudflared tunnel --url http://localhost:8787
