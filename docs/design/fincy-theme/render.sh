#!/usr/bin/env bash
# Renders stills of prototype.html (screens/) and the four boards (fincy-{dark,light}.png, fincy-{dark,light}-new.png)
# with headless Chrome. macOS path; override with CHROME=...
# Env: OUT=<dir for stills, default screens>, SUFFIX=<appended to every still hash>, STILLS_ONLY=1 (skip the boards),
# GPU=cpu (stills with --disable-gpu CPU raster instead of SwiftShader; orbs then paint their CSS fallback; used for the layout proof).
set -euo pipefail
cd "$(dirname "$0")"
CHROME="${CHROME:-/Applications/Google Chrome.app/Contents/MacOS/Google Chrome}"
OUT="${OUT:-screens}"
SUFFIX="${SUFFIX:-}"
mkdir -p "$OUT"
case "$OUT" in /*) ;; *) OUT="$PWD/$OUT" ;; esac
GPUFLAGS=(--use-angle=swiftshader --enable-unsafe-swiftshader)
[ "${GPU:-}" = cpu ] && GPUFLAGS=(--disable-gpu)
shot() { # out, width, height, url
  rm -f "$1"
  "$CHROME" --headless=new "${GPUFLAGS[@]}" --hide-scrollbars --force-device-scale-factor=2 \
    --virtual-time-budget=4000 --window-size="$2,$3" --screenshot="$1" "$4" 2>/dev/null
  [ -s "$1" ] || { echo "failed $1"; exit 1; }
}
views=(home insights budgets splits detail split cat add chooser who signin otp swipes sms import lock profile settings alltx inbox group person settle countdown block paywall trendslocked year milestones rules invite upi language help)
names=(01-home 02-insights 03-budgets 04-splits 05-detail 06-split 07-categorise 08-add 09-chooser 10-split-who 11-signin 12-otp 13-swipes 14-sms 15-import 16-lock 17-profile 18-settings 19-alltx 20-inbox 21-group 22-person 23-settle 24-countdown 25-block 26-paywall 27-trends-locked 28-year 29-milestones 30-rules 31-invite 32-upi 33-language 34-help)
for theme in dark light; do
  for i in "${!views[@]}"; do
    shot "$OUT/$theme-${names[$i]}.png" 390 844 "file://$PWD/prototype.html#still-$theme-${views[$i]}$SUFFIX"
  done
done
board() { # the boards are only images, no WebGL: software raster is enough and SwiftShader hangs on the tall pages
  rm -f "$1"
  "$CHROME" --headless=new --disable-gpu --hide-scrollbars --force-device-scale-factor=2 \
    --virtual-time-budget=4000 --window-size="$2,$3" --screenshot="$1" "$4" 2>/dev/null
  [ -s "$1" ] || { echo "failed $1"; exit 1; }
}
if [ "${STILLS_ONLY:-}" != 1 ]; then for theme in dark light; do
  board "$PWD/fincy-$theme.png" 1896 3120 "file://$PWD/board.html#$theme"
  board "$PWD/fincy-$theme-new.png" 1896 9000 "file://$PWD/board-new.html#$theme"
done; fi
echo "Rendered to $PWD"
