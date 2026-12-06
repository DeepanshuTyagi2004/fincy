#!/bin/sh
# Fails if a tracked or untracked-but-not-ignored .env* file (except .env.example)
# holds a plaintext value, or if a .env.keys* file is tracked (DECISIONS #79).
# Encrypted values start with "encrypted:"; DOTENV_PUBLIC_KEY* lines and comments are allowed.
cd "$(git rev-parse --show-toplevel)" || exit 1
bad=0
files=$(git ls-files -co --exclude-standard | grep -E '(^|/)\.env[^/]*$' | grep -vE '(^|/)\.env\.example$')
for f in $files; do
  case "$f" in
    */.env.keys*|.env.keys*) echo "FAIL: $f is a private key file and must not be committed"; bad=1; continue ;;
  esac
  [ -f "$f" ] || continue
  out=$(grep -vE '^[[:space:]]*(#|$)' "$f" | grep -vE '^DOTENV_PUBLIC_KEY[A-Z_]*=' | grep -vE '^[A-Za-z_][A-Za-z0-9_]*="?encrypted:[^"[:space:]]+"?[[:space:]]*$' | cut -d= -f1)
  if [ -n "$out" ]; then
    echo "FAIL: $f has non-encrypted values for: $(echo "$out" | tr '\n' ' ')"
    echo "      fix: dotenvx encrypt -f $f   (or dotenvx set KEY value -f $f)"
    bad=1
  fi
done
[ "$bad" -eq 0 ] && echo "env files OK (all values encrypted)"
exit "$bad"
