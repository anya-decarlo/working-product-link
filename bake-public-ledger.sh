#!/bin/bash
# Bakes the locally-running Public Ledger API (localhost:8787) into static
# JSON files under public-ledger/api/, so the hosted snapshot serves real data.
# Requires: Public Ledger running via `npm start` in its repo dir.
# Usage: ./bake-public-ledger.sh [/path/to/Public-Ledger]
set -e
REPO="${1:-/tmp/Public-Ledger}"
SITE="$(cd "$(dirname "$0")" && pwd)/public-ledger"
BASE="http://127.0.0.1:8787"

curl -sf "$BASE/api/status" -o /dev/null || { echo "Public Ledger isn't running on :8787 — run \`npm start\` in $REPO first"; exit 1; }

mkdir -p "$SITE/api/profile" "$SITE/api/consistency"

for ep in cards bills superpacs ticker finance-overview status; do
  curl -sf "$BASE/api/$ep" -o "$SITE/api/$ep.json" && echo "baked api/$ep.json" || echo "skipped api/$ep (not ready)"
done

# one file per person, straight from the app's own config
node --input-type=module -e "
import fs from 'node:fs';
const cfg = JSON.parse(fs.readFileSync('$REPO/data/config.json','utf8'));
fs.writeFileSync('/tmp/pl-ids.txt', cfg.people.map(p=>p.id).join('\n'));
console.log('people:', cfg.people.length);
"
n=0
while read -r id; do
  curl -sf "$BASE/api/profile?id=$id" -o "$SITE/api/profile/$id.json" && n=$((n+1))
  curl -sf "$BASE/api/consistency?id=$id" -o "$SITE/api/consistency/$id.json" 2>/dev/null || rm -f "$SITE/api/consistency/$id.json"
done < /tmp/pl-ids.txt
echo "baked $n profiles"
echo "done — commit + push to deploy"
