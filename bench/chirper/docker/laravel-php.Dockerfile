# syntax=docker/dockerfile:1
# Build context: the upstream laravel-php app, plus docker/ as the context `scripts`. Laravel Cloud runs it with PHP 8.5 and Octane on
# FrankenPHP. Here the FrankenPHP image gives both.
FROM dunglas/frankenphp:1-php8.5-bookworm
COPY --from=composer:2 /usr/bin/composer /usr/bin/composer
RUN install-php-extensions pdo_mysql pcntl opcache zip \
    && cp "$PHP_INI_DIR/php.ini-production" "$PHP_INI_DIR/php.ini"
WORKDIR /app
COPY . .
# EXTRA_CA_FILE in build.sh adds a CA for a network that intercepts TLS.
RUN --mount=type=secret,id=extra_ca,required=false \
    if [ -s /run/secrets/extra_ca ]; then export SSL_CERT_FILE=/tmp/ca.pem \
        && cat /etc/ssl/certs/ca-certificates.crt /run/secrets/extra_ca > /tmp/ca.pem; fi \
    && composer install --no-dev --prefer-dist --optimize-autoloader --no-interaction \
    && rm -f /tmp/ca.pem
COPY --from=scripts --chmod=755 chirper-php.sh /usr/local/bin/chirper
ENTRYPOINT ["chirper"]
CMD ["serve"]
