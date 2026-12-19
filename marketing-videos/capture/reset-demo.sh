#!/usr/bin/env bash
# Resets the *scratch copy* of the backend to the app's own demo data
# (backend/database/seeders/DemoSeeder.php) and prepares the demo student for a
# capture session. It never touches the original backend/ folder.
#
#   BACKEND=/path/to/scratch/backend capture/reset-demo.sh [lesson1-watched]
set -euo pipefail
: "${BACKEND:?set BACKEND to a scratch copy of backend/ (see README)}"
API="${API:-http://127.0.0.1:8000/api}"

cd "$BACKEND"
php artisan migrate:fresh --force >/dev/null
php artisan db:seed --force >/dev/null
php artisan db:seed --class=DemoSeeder --force >/dev/null

if [ "${1:-}" = "lesson1-watched" ]; then
  # The demo student has watched lesson 1 (through the real API) but has not
  # taken its quiz yet, so every later lesson is still locked.
  TOKEN=$(curl -s -X POST "$API/login" -H 'Accept: application/json' -H 'Content-Type: application/json' \
    -d '{"email":"student@manarat.test","password":"password"}' | python3 -c 'import sys,json; d=json.load(sys.stdin); print(d.get("token") or d.get("access_token") or d["data"]["token"])')
  curl -s -X POST "$API/lessons/1/progress" -H "Authorization: Bearer $TOKEN" -H 'Accept: application/json' \
    -H 'Content-Type: application/json' -d '{"seconds":635,"completed":true}'
  echo
fi
echo "demo data ready"
