#!/bin/sh
# `serve` caches the config and routes, as the upstream build command does, then starts Octane.
# The caches run here, not in the image, because they read the environment of the container.
# Any other arguments go to artisan, such as `migrate --force`.
set -eu
cd /app
if [ "${1:-}" = serve ]; then
	php artisan config:cache >/dev/null
	php artisan route:cache >/dev/null
	exec php artisan octane:frankenphp --host=0.0.0.0 --port=8000 --workers="${OCTANE_WORKERS:-4}"
fi
exec php artisan "$@"
