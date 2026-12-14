#!/bin/sh
# Prepares the application, then hands over to Apache.
set -e
cd /var/www/html

# Platforms such as Render tell the container which port to listen on.
if [ -n "$PORT" ] && [ "$PORT" != "80" ]; then
  sed -ri "s/^Listen 80$/Listen ${PORT}/" /etc/apache2/ports.conf
  sed -ri "s/<VirtualHost \*:80>/<VirtualHost *:${PORT}>/" /etc/apache2/sites-available/000-default.conf
fi

if [ -z "$APP_KEY" ] && [ ! -f .env ]; then
  echo "ERROR: APP_KEY is not set. Generate one with: php artisan key:generate --show" >&2
  exit 1
fi

# SQLite deployments: create the database file on first start.
if [ "${DB_CONNECTION:-sqlite}" = "sqlite" ]; then
  DB_FILE="${DB_DATABASE:-/var/www/html/database/database.sqlite}"
  mkdir -p "$(dirname "$DB_FILE")"
  [ -f "$DB_FILE" ] || touch "$DB_FILE"
  chown -R www-data:www-data "$(dirname "$DB_FILE")"
fi

php artisan storage:link --force >/dev/null 2>&1 || true
php artisan migrate --force
# Creates the first administrator from ADMIN_* variables (no-op if it exists).
php artisan db:seed --force
php artisan config:cache
php artisan route:cache

chown -R www-data:www-data storage bootstrap/cache
exec "$@"
