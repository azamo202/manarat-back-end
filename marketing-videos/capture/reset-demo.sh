#!/usr/bin/env bash
# Resets the *scratch copy* of the backend to the app's own demo data
# (backend/database/seeders/DemoSeeder.php) and prepares the demo student for a
# capture session. It never touches the original backend/ folder.
#
#   BACKEND=/path/to/scratch/backend capture/reset-demo.sh [lesson1-watched|lesson1-partial]
set -euo pipefail
: "${BACKEND:?set BACKEND to a scratch copy of backend/ (see README)}"
API="${API:-http://127.0.0.1:8000/api}"

cd "$BACKEND"
php artisan migrate:fresh --force >/dev/null
php artisan db:seed --force >/dev/null
php artisan db:seed --class=DemoSeeder --force >/dev/null

# States (all set through the app's real API, as the demo student):
#   lesson1-watched   lesson 1 watched to the end, its quiz not taken → later lessons locked
#   lesson1-partial   lesson 1 stopped part-way (4 min 20 s of 10 min)
progress() {
  TOKEN=$(curl -s -X POST "$API/login" -H 'Accept: application/json' -H 'Content-Type: application/json' \
    -d '{"email":"student@manarat.test","password":"password"}' | python3 -c 'import sys,json; d=json.load(sys.stdin); print(d.get("token") or d.get("access_token") or d["data"]["token"])')
  curl -s -X POST "$API/lessons/1/progress" -H "Authorization: Bearer $TOKEN" -H 'Accept: application/json' \
    -H 'Content-Type: application/json' -d "$1"
  echo
}
case "${1:-}" in
  lesson1-watched) progress '{"seconds":635,"completed":true}' ;;
  lesson1-partial) progress '{"seconds":260,"completed":false}' ;;
esac
echo "demo data ready"
