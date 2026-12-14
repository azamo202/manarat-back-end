#!/usr/bin/env bash
# First-time local setup + start of the API on http://localhost:8000
#   scripts/dev.sh          # set up (if needed) and serve
#   scripts/dev.sh --demo   # also load sample courses, quizzes and two demo accounts
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT/backend"

[ -d vendor ] || composer install
if [ ! -f .env ]; then
  cp .env.example .env
  php artisan key:generate
fi
[ -f database/database.sqlite ] || touch database/database.sqlite
php artisan migrate
php artisan storage:link --force >/dev/null 2>&1 || true
php artisan db:seed
if [ "${1:-}" = "--demo" ]; then php artisan db:seed --class=DemoSeeder; fi

echo
echo "API:  http://localhost:8000/api"
echo "App:  cd app && flutter run -d chrome     (or any other device)"
echo
php artisan serve --host=0.0.0.0 --port=8000
