#!/usr/bin/env bash
# Makes a mess on purpose, the way real work does:
#   - .env with a (fake) API key
#   - debug.log
#   - a console.log debug line inside add() in src/math.js
# Your job is to make sure none of it ends up in a commit.
set -euo pipefail

root="$(git rev-parse --show-toplevel 2>/dev/null)" || { echo "Run this inside the sandbox repo." >&2; exit 1; }
cd "$root"

cat > .env <<'ENV'
# Local settings. NEVER commit this file.
PAYMENTS_API_KEY=sk_test_FAKE_51Hx9ZaptaWorkshopDoNotUse0000
DATABASE_URL=postgres://dev:dev@localhost:5432/sandbox
ENV

{
  echo "[$(date '+%Y-%m-%d %H:%M:%S')] debug: add() called with a=2 b=3"
  echo "[$(date '+%Y-%m-%d %H:%M:%S')] debug: add() returned -1"
} >> debug.log

if [ -f src/math.js ] && ! grep -q "console.log('debug add'" src/math.js; then
  tmp="$(mktemp)"
  awk '{ print } /^function add\(a, b\) \{/ { print "  console.log('"'"'debug add'"'"', a, b);" }' src/math.js > "$tmp"
  cat "$tmp" > src/math.js
  rm -f "$tmp"
fi

echo "Mess created:"
echo "  .env          fake secret       -> must never be committed (add it to .gitignore)"
echo "  debug.log     log file          -> must never be committed"
echo "  src/math.js   console.log line  -> remove before you commit"
echo
echo "Next: git status -s, then git add -p, then git diff --staged."
