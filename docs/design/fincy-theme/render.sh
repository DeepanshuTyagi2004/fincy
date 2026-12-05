#!/usr/bin/env bash
# Renders stills of prototype.html (screens/) and the two boards (fincy-dark.png, fincy-light.png)
# with headless Chrome. macOS path; override with CHROME=...
set -euo pipefail
cd "$(dirname "$0")"
CHROME="${CHROME:-/Applications/Google Chrome.app/Contents/MacOS/Google Chrome}"
shot() { # out, width, height, url
  "$CHROME" --headless=new --disable-gpu --hide-scrollbars --force-device-scale-factor=2 \
    --virtual-time-budget=4000 --window-size="$2,$3" --screenshot="$PWD/$1" "$4" 2>/dev/null
}
views=(home insights budgets splits detail split cat add chooser who)
names=(01-home 02-insights 03-budgets 04-splits 05-detail 06-split 07-categorise 08-add 09-chooser 10-split-who)
for theme in dark light; do
  for i in "${!views[@]}"; do
    shot "screens/$theme-${names[$i]}.png" 390 844 "file://$PWD/prototype.html#still-$theme-${views[$i]}"
  done
done
for theme in dark light; do shot "fincy-$theme.png" 1896 3120 "file://$PWD/board.html#$theme"; done
echo "Rendered to $PWD"
