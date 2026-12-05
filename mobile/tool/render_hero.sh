#!/usr/bin/env bash
# Renders the Home hero sculpture (art only, no text or glass) for both themes
# with headless Chrome, then writes the Flutter resolution-aware variants:
#   assets/images/hero_{dark,light}.png (1x, 390x448), 2.0x/ (780x896), 3.0x/ (1170x1344).
# macOS path; override with CHROME=... Needs Pillow only for the 1x and 2x resizes
# (PYTHON=path/to/python with Pillow; defaults to python3).
set -euo pipefail
cd "$(dirname "$0")/.."
CHROME="${CHROME:-/Applications/Google Chrome.app/Contents/MacOS/Google Chrome}"
PYTHON="${PYTHON:-python3}"
out=assets/images
mkdir -p "$out/2.0x" "$out/3.0x"
for theme in dark light; do
  "$CHROME" --headless=new --disable-gpu --hide-scrollbars --force-device-scale-factor=3 \
    --virtual-time-budget=4000 --window-size=390,448 \
    --screenshot="$PWD/$out/3.0x/hero_$theme.png" "file://$PWD/tool/hero/hero.html#$theme" 2>/dev/null
  "$PYTHON" - "$out" "$theme" <<'PY'
import sys
from PIL import Image
out, theme = sys.argv[1:3]
img = Image.open(f"{out}/3.0x/hero_{theme}.png").convert("RGB")
img.resize((780, 896), Image.LANCZOS).save(f"{out}/2.0x/hero_{theme}.png", optimize=True)
img.resize((390, 448), Image.LANCZOS).save(f"{out}/hero_{theme}.png", optimize=True)
img.save(f"{out}/3.0x/hero_{theme}.png", optimize=True)
PY
done
echo "Rendered to $PWD/$out"
