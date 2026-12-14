# syntax=docker/dockerfile:1
#
# One image for the whole platform: the Laravel API *and* the Flutter web
# app (served from Laravel's public/ folder), behind Apache.
#
#   docker build -t manarat .
#   docker run -p 8080:80 --env-file backend/.env manarat

# ── 1. Flutter web app ──────────────────────────────────────────────────────
FROM debian:bookworm-slim AS web
ARG FLUTTER_VERSION=3.50.3
RUN apt-get update \
 && apt-get install -y --no-install-recommends ca-certificates curl git unzip xz-utils \
 && rm -rf /var/lib/apt/lists/*
RUN git clone --depth 1 --branch "$FLUTTER_VERSION" https://github.com/flutter/flutter.git /opt/flutter
ENV PATH="/opt/flutter/bin:${PATH}"
RUN git config --global --add safe.directory /opt/flutter && flutter config --no-analytics && flutter precache --web

WORKDIR /src/app
COPY app/pubspec.yaml app/pubspec.lock ./
RUN flutter pub get
COPY app/ ./
# No API_BASE_URL: on the web the app calls the server it was loaded from.
# --no-web-resources-cdn keeps the renderer self-hosted (no third-party CDN).
RUN flutter build web --release --no-web-resources-cdn

# ── 2. PHP dependencies ─────────────────────────────────────────────────────
FROM composer:2 AS vendor
WORKDIR /src
COPY backend/composer.json backend/composer.lock ./
RUN composer install --no-dev --no-interaction --no-scripts --no-autoloader --prefer-dist
COPY backend/ ./
RUN composer dump-autoload --no-dev --optimize --no-scripts

# ── 3. Runtime ──────────────────────────────────────────────────────────────
FROM php:8.3-apache
RUN apt-get update \
 && apt-get install -y --no-install-recommends libzip-dev libsqlite3-dev \
 && docker-php-ext-install pdo_mysql pdo_sqlite zip bcmath opcache \
 && a2enmod rewrite headers expires \
 && rm -rf /var/lib/apt/lists/*

ENV APACHE_DOCUMENT_ROOT=/var/www/html/public
RUN sed -ri -e 's!/var/www/html!${APACHE_DOCUMENT_ROOT}!g' /etc/apache2/sites-available/*.conf \
 && printf '<Directory /var/www/html/public>\n    AllowOverride All\n    Require all granted\n</Directory>\n' \
      > /etc/apache2/conf-available/manarat.conf \
 && a2enconf manarat \
 && { echo 'upload_max_filesize=64M'; echo 'post_max_size=70M'; echo 'memory_limit=256M'; echo 'expose_php=Off'; } \
      > /usr/local/etc/php/conf.d/manarat.ini

WORKDIR /var/www/html
COPY --from=vendor /src/ ./
COPY --from=web /src/app/build/web/ ./public/
COPY docker/entrypoint.sh /usr/local/bin/manarat-entrypoint
RUN chmod +x /usr/local/bin/manarat-entrypoint \
 && chown -R www-data:www-data storage bootstrap/cache

EXPOSE 80
ENTRYPOINT ["manarat-entrypoint"]
CMD ["apache2-foreground"]
