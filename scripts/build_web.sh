#!/usr/bin/env bash
# Builds the Flutter web app and installs it into the Laravel public/ folder,
# so one server (or one shared-hosting account) serves both the API and the app.
#
#   scripts/build_web.sh                       # app talks to the same origin (/api)
#   API_BASE_URL=https://api.example.com/api scripts/build_web.sh
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
PUBLIC="$ROOT/backend/public"

cd "$ROOT/app"
flutter pub get
flutter build web --release --no-web-resources-cdn \
  ${API_BASE_URL:+--dart-define=API_BASE_URL=$API_BASE_URL}

# Remove the previous build (only files that belong to the web app).
rm -rf "$PUBLIC/assets" "$PUBLIC/canvaskit" "$PUBLIC/icons"
rm -f "$PUBLIC"/index.html "$PUBLIC"/main.dart.* "$PUBLIC"/flutter*.js \
      "$PUBLIC"/manifest.json "$PUBLIC"/version.json "$PUBLIC"/favicon.png "$PUBLIC"/.last_build_id

cp -R build/web/. "$PUBLIC/"
echo "✔ Web app installed into backend/public"
