#!/usr/bin/env bash
# Renders stills of prototype.html (screens/) and the two boards (fincy-dark.png, fincy-light.png)
# with headless Chrome. macOS path; override with CHROME=...
# Env: OUT=<dir for stills, default screens>, SUFFIX=<appended to every still hash>, STILLS_ONLY=1 (skip the boards).
set -euo pipefail
cd "$(dirname "$0")"
CHROME="${CHROME:-/Applications/Google Chrome.app/Contents/MacOS/Google Chrome}"
OUT="${OUT:-screens}"
SUFFIX="${SUFFIX:-}"
mkdir -p "$OUT"
case "$OUT" in /*) ;; *) OUT="$PWD/$OUT" ;; esac
shot() { # out, width, height, url
  "$CHROME" --headless=new --disable-gpu --hide-scrollbars --force-device-scale-factor=2 \
    --virtual-time-budget=4000 --window-size="$2,$3" --screenshot="$1" "$4" 2>/dev/null
}
views=(home insights budgets splits detail split cat add chooser who)
names=(01-home 02-insights 03-budgets 04-splits 05-detail 06-split 07-categorise 08-add 09-chooser 10-split-who)
for theme in dark light; do
  for i in "${!views[@]}"; do
    shot "$OUT/$theme-${names[$i]}.png" 390 844 "file://$PWD/prototype.html#still-$theme-${views[$i]}$SUFFIX"
  done
done
if [ "${STILLS_ONLY:-}" != 1 ]; then for theme in dark light; do shot "$PWD/fincy-$theme.png" 1896 3120 "file://$PWD/board.html#$theme"; done; fi
echo "Rendered to $PWD"
