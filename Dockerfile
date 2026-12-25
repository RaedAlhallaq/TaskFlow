# Dockerfile for the Laravel + Livewire web application (TaskFlow)
# Build context: repository root (TaskFlow/)

FROM php:8.3-cli-alpine

# System dependencies + PHP extensions required by Laravel
RUN apk add --no-cache \
        git \
        unzip \
        libzip-dev \
        sqlite-dev \
    && docker-php-ext-install zip pdo pdo_sqlite

# Composer
COPY --from=composer:2 /usr/bin/composer /usr/bin/composer

WORKDIR /app

# Install PHP dependencies first (better layer caching)
# --no-scripts: post-autoload-dump needs artisan, which is copied next
COPY laravel-app/composer.json laravel-app/composer.lock ./
RUN composer install --no-dev --optimize-autoloader --no-interaction --prefer-dist --no-scripts

# Copy application source
COPY laravel-app/ ./

# Re-run autoload + package discovery now that artisan exists
RUN composer dump-autoload --optimize --no-interaction

# Prepare runtime environment
RUN cp .env.example .env \
    && php artisan key:generate --force \
    && rm -f database/database.sqlite \
    && touch database/database.sqlite \
    && php artisan migrate --seed --force

EXPOSE 8000

HEALTHCHECK --interval=30s --timeout=5s --start-period=20s --retries=3 \
    CMD ["php", "-r", "exit(@file_get_contents('http://127.0.0.1:8000/up') === false ? 1 : 0);"]

CMD ["php", "artisan", "serve", "--host=0.0.0.0", "--port=8000", "--no-reload"]
