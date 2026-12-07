#!/bin/sh
# Runs a flutter command with the dotenvx-encrypted app config (DECISIONS #79).
#   mobile/tool/with_env.sh [dev|production] <flutter args...>
#   e.g. with_env.sh dev run   |   with_env.sh production build appbundle
# Needs mobile/.env.keys (dev) or DOTENV_PRIVATE_KEY[_PRODUCTION] in the environment.
# Writes the git-ignored google-services.json / GoogleService-Info.plist from the *_B64 vars.
set -eu
MOBILE_DIR=$(cd "$(dirname "$0")/.." && pwd)
ROOT_DIR=$(dirname "$MOBILE_DIR")
# Absolute, so the re-run below works after the cd whatever path called us.
SELF="$MOBILE_DIR/tool/$(basename "$0")"
DOTENVX_VERSION=2.38.2

if [ "${1:-}" = "--inner" ]; then
  shift
  # Runs with the decrypted variables in the environment.
  if [ -n "${GOOGLE_SERVICES_JSON_B64:-}" ]; then
    printf '%s' "$GOOGLE_SERVICES_JSON_B64" | base64 -d > "$MOBILE_DIR/android/app/google-services.json"
  fi
  if [ -n "${GOOGLE_SERVICE_INFO_PLIST_B64:-}" ]; then
    printf '%s' "$GOOGLE_SERVICE_INFO_PLIST_B64" | base64 -d > "$MOBILE_DIR/ios/Runner/GoogleService-Info.plist"
  fi
  cd "$MOBILE_DIR"
  # Empty values are skipped so the Dart defaults apply.
  [ -z "${FINCY_API_URL:-}" ] || set -- "$@" "--dart-define=FINCY_API_URL=$FINCY_API_URL"
  [ -z "${FINCY_ENTITLEMENT_PUBLIC_KEY:-}" ] || set -- "$@" "--dart-define=FINCY_ENTITLEMENT_PUBLIC_KEY=$FINCY_ENTITLEMENT_PUBLIC_KEY"
  exec flutter "$@"
fi

mode=dev
case "${1:-}" in
  dev|production) mode=$1; shift ;;
esac
[ "$#" -gt 0 ] || { echo "usage: with_env.sh [dev|production] <flutter args...>" >&2; exit 2; }
if [ "$mode" = production ]; then envfile=.env.production; else envfile=.env; fi

cd "$MOBILE_DIR"
if [ -x "$ROOT_DIR/backend/node_modules/.bin/dotenvx" ]; then
  exec "$ROOT_DIR/backend/node_modules/.bin/dotenvx" run -q -f "$envfile" -- "$SELF" --inner "$@"
fi
exec npx --yes "@dotenvx/dotenvx@$DOTENVX_VERSION" run -q -f "$envfile" -- "$SELF" --inner "$@"
