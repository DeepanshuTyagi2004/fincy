#!/usr/bin/env bash
# Runs the DOM self-test of prototype.html (#selftest) in headless Chrome.
# macOS path; override with CHROME=...  Exit 0 only when DONE is printed and nothing FAILed.
set -euo pipefail
cd "$(dirname "$0")"
CHROME="${CHROME:-/Applications/Google Chrome.app/Contents/MacOS/Google Chrome}"
dom="$("$CHROME" --headless=new --use-angle=swiftshader --enable-unsafe-swiftshader --virtual-time-budget=400000 --dump-dom \
  "file://$PWD/prototype.html#selftest" 2>/dev/null || true)"
out="$(printf '%s' "$dom" | python3 -c '
import re, sys, html
m = re.search(r"<pre id=\"selftest-out\"[^>]*>(.*?)</pre>", sys.stdin.read(), re.S)
if m:
    print(html.unescape(re.sub(r"<[^>]+>", "", m.group(1))))
')"
if [ -z "$out" ]; then echo "no selftest output"; exit 1; fi
printf '%s\n' "$out"
if printf '%s\n' "$out" | grep -q '^DONE' && ! printf '%s\n' "$out" | grep -q '^FAIL'; then exit 0; fi
exit 1
