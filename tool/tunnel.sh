#!/bin/sh
# Serves the local backend on a public https URL through a Cloudflare Tunnel, so
# a release build on a phone works without a cable to this machine.
#   npm run tunnel        backend + tunnel; prints the public URL
#   npm run tunnel:apk    same, then builds a release APK on that URL and
#                         installs it on the connected phone (adb)
# The backend, the tunnel and Postgres run on this machine: keep it awake and
# this script running while the phone uses the app. Ctrl-C stops both.
#
# Quick tunnel (default): no Cloudflare account, but a new
# https://<random>.trycloudflare.com URL on every start, so the APK has to be
# rebuilt (npm run tunnel:apk) after each restart.
# Fixed URL: create a named tunnel in the Cloudflare dashboard (Zero Trust >
# Networks > Tunnels) that routes a hostname to http://localhost:$PORT, then
# set CLOUDFLARE_TUNNEL_TOKEN and FINCY_PUBLIC_URL (https://api.example.com)
# in the environment. An APK built once then keeps working across restarts.
# ngrok (fixed URL, no own domain needed): run `ngrok config add-authtoken
# <token>` once, claim the free static domain in the ngrok dashboard (Domains),
# then set NGROK_DOMAIN=<name>.ngrok-free.app (in the shell or in the
# git-ignored .tunnel/ngrok.env). When NGROK_DOMAIN is set, ngrok is used
# instead of Cloudflare.
set -eu
ROOT_DIR=$(cd "$(dirname "$0")/.." && pwd)
PORT=${PORT:-3210}
STATE_DIR="$ROOT_DIR/.tunnel"
mkdir -p "$STATE_DIR"
BACKEND_LOG="$STATE_DIR/backend.log"
TUNNEL_LOG="$STATE_DIR/cloudflared.log"
# Local, git-ignored settings (for example NGROK_DOMAIN=...).
# shellcheck disable=SC1091
if [ -f "$STATE_DIR/ngrok.env" ]; then . "$STATE_DIR/ngrok.env"; fi

apk=false
[ "${1:-}" = "--apk" ] && apk=true

if [ -n "${NGROK_DOMAIN:-}" ]; then
  command -v ngrok >/dev/null 2>&1 || {
    echo "ngrok is not installed: brew install ngrok" >&2
    exit 1
  }
else
  command -v cloudflared >/dev/null 2>&1 || {
    echo "cloudflared is not installed: brew install cloudflared" >&2
    exit 1
  }
fi

pids=""
cleanup() {
  # shellcheck disable=SC2086
  [ -z "$pids" ] || kill $pids 2>/dev/null || true
}
trap cleanup EXIT INT TERM

wait_for() { # url, seconds
  i=0
  until curl -fsS -o /dev/null "$1" 2>/dev/null; do
    i=$((i + 1))
    [ "$i" -lt "$2" ] || return 1
    sleep 1
  done
}

echo "Starting Postgres (docker compose)..."
(cd "$ROOT_DIR" && docker compose up -d --wait postgres >/dev/null)

if curl -fsS -o /dev/null "http://localhost:$PORT/health" 2>/dev/null; then
  echo "Backend already answering on port $PORT; using it."
  echo "  (For correct per-client rate limits, start it with TRUST_PROXY_HOPS=1.)"
else
  echo "Starting backend on port $PORT (log: $BACKEND_LOG)..."
  # One proxy (cloudflared) sits in front, so rate limits see the real client IP.
  # Values already in the environment win over backend/.env (dotenvx default).
  (cd "$ROOT_DIR/backend" && PORT=$PORT TRUST_PROXY_HOPS=1 npm run dev >"$BACKEND_LOG" 2>&1) &
  pids="$pids $!"
  wait_for "http://localhost:$PORT/health" 60 || {
    echo "Backend did not start; see $BACKEND_LOG" >&2
    exit 1
  }
fi

if [ -n "${NGROK_DOMAIN:-}" ]; then
  TUNNEL_LOG="$STATE_DIR/ngrok.log"
  echo "Starting ngrok on https://$NGROK_DOMAIN (log: $TUNNEL_LOG)..."
  ngrok http "http://localhost:$PORT" --url "https://$NGROK_DOMAIN" \
    --log stdout --log-format logfmt >"$TUNNEL_LOG" 2>&1 &
  pids="$pids $!"
  url="https://$NGROK_DOMAIN"
elif [ -n "${CLOUDFLARE_TUNNEL_TOKEN:-}" ]; then
  echo "Starting Cloudflare Tunnel (log: $TUNNEL_LOG)..."
  [ -n "${FINCY_PUBLIC_URL:-}" ] || {
    echo "Set FINCY_PUBLIC_URL to the named tunnel's https hostname." >&2
    exit 1
  }
  cloudflared tunnel --no-autoupdate run --token "$CLOUDFLARE_TUNNEL_TOKEN" >"$TUNNEL_LOG" 2>&1 &
  pids="$pids $!"
  url=${FINCY_PUBLIC_URL%/}
else
  echo "Starting Cloudflare Tunnel (log: $TUNNEL_LOG)..."
  cloudflared tunnel --no-autoupdate --url "http://localhost:$PORT" >"$TUNNEL_LOG" 2>&1 &
  pids="$pids $!"
  url=""
  i=0
  while [ -z "$url" ]; do
    url=$(grep -o 'https://[a-z0-9-]*\.trycloudflare\.com' "$TUNNEL_LOG" | head -n 1 || true)
    i=$((i + 1))
    [ "$i" -lt 60 ] || { echo "No tunnel URL; see $TUNNEL_LOG" >&2; exit 1; }
    [ -n "$url" ] || sleep 1
  done
fi

# A new hostname can take a few seconds to resolve.
wait_for "$url/health" 90 || {
  echo "Tunnel $url does not reach the backend; see $TUNNEL_LOG" >&2
  exit 1
}
printf '%s\n' "$url" >"$STATE_DIR/url"
echo ""
echo "Backend is public at: $url"
echo ""

if $apk; then
  echo "Building the release APK for $url ..."
  # The exported value wins over FINCY_API_URL in mobile/.env.
  # Debug-signed: this APK is only for the connected phone.
  FINCY_DEBUG_SIGNING=1 FINCY_API_URL=$url "$ROOT_DIR/mobile/tool/with_env.sh" build apk --release
  apk_file="$ROOT_DIR/mobile/build/app/outputs/flutter-apk/app-release.apk"
  echo "Installing on the connected phone..."
  adb install -r "$apk_file"
  echo "Installed. Unplug the phone; the app talks to $url."
fi

echo "Keep this running while you use the app. Ctrl-C stops the backend and the tunnel."
wait
