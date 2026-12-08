#!/bin/sh
# Runs Laravel's k6 profiles against each app, one app and one profile at a time.
#
#   scripts/run.sh [results-dir]
#
# APPS and PROFILES choose what runs. Each run gets a new MySQL container, migrates and seeds it,
# starts the app and the edge, and runs k6 with the flags of upstream k6/run.sh.
set -eu
cd "$(dirname "$0")/.."
here=$(pwd)

APPS=${APPS:-"lararoc laravel-rust laravel-rust-pin laravel-rust-pin-musl laravel-php"}
PROFILES=${PROFILES:-"ramp steady"}
results=${1:-results/$(date +%Y-%m-%d)-$(sysctl -n machdep.cpu.brand_string 2>/dev/null | tr 'A-Z ' 'a-z-' || echo linux)}
mkdir -p "$results"
results=$(cd "$results" && pwd)

net=chirper-bench
# BENCHMARK_JS replaces the upstream script, for a dry run or scripts/pause.sh.
benchmark=${BENCHMARK_JS:-$here/vendor/upstream/k6/benchmark.js}
app_key=base64:YmVuY2htYXJrLWZpeHR1cmUta2V5LW5vdC1zZWNyZXQ=

image() {
	case "$1" in
	lararoc) echo chirper-lararoc ;;
	laravel-rust) echo chirper-laravel-rust ;;
	laravel-rust-pin) echo chirper-laravel-rust-pin ;;
	laravel-rust-pin-musl) echo chirper-laravel-rust-pin-musl ;;
	laravel-php) echo chirper-laravel-php ;;
	*) echo "unknown app: $1" >&2; exit 2 ;;
	esac
}

# The upstream seed is a migration in the Rust app and a seeder in lararoc.
migrate_args() {
	case "$1" in
	lararoc) echo "migrate --force --seed" ;;
	*) echo "migrate --force" ;;
	esac
}

cleanup() {
	docker rm -f -v chirper-k6 chirper-edge chirper-app chirper-mysql >/dev/null 2>&1 || true
	docker network rm "$net" >/dev/null 2>&1 || true
}

probe() {
	docker run --rm --network "$net" alpine:3.22 "$@"
}

run_one() {
	app=$1
	profile=$2
	out=$results/$app-$profile
	rm -rf "$out"
	mkdir -p "$out"
	cleanup
	docker network create "$net" >/dev/null

	cat > "$out/app.env" <<EOF
APP_ENV=production
APP_DEBUG=false
APP_KEY=$app_key
APP_URL=http://edge
DB_CONNECTION=mysql
DATABASE_URL=mysql://root@mysql:3306/chirper
DB_MAX_CONNECTIONS=20
LOG_CHANNEL=stderr
LOG_LEVEL=warning
SERVER_HOST=0.0.0.0
EOF
	[ -z "${ROC_MAX_THREADS:-}" ] || echo "ROC_MAX_THREADS=$ROC_MAX_THREADS" >> "$out/app.env"
	# The upstream settings for Laravel PHP. Laravel reads DB_URL, not DATABASE_URL.
	if [ "$app" = laravel-php ]; then
		cat >> "$out/app.env" <<EOF
DB_URL=mysql://root@mysql:3306/chirper
OCTANE_SERVER=frankenphp
OCTANE_WORKERS=4
BENCHMARK_CPU_PROFILE=false
EOF
	fi

	docker run -d --name chirper-mysql --network "$net" --network-alias mysql \
		--cpus=2 --memory=4g -e MYSQL_ALLOW_EMPTY_PASSWORD=yes -e MYSQL_DATABASE=chirper mysql:8.4 >/dev/null
	i=0
	until docker exec chirper-mysql mysql -uroot -h127.0.0.1 --protocol=tcp -e 'select 1' >/dev/null 2>&1; do
		i=$((i + 1))
		[ "$i" -lt 120 ] || { echo "MySQL did not start" >&2; exit 1; }
		sleep 1
	done

	# shellcheck disable=SC2046
	docker run --rm --network "$net" --env-file "$out/app.env" "$(image "$app")" $(migrate_args "$app") > "$out/migrate.log" 2>&1
	docker exec chirper-mysql mysql -uroot -N chirper -e 'select count(*) from authors; select count(*) from chirps' | tr '\n' ' ' > "$out/counts.txt"
	[ "$(cat "$out/counts.txt")" = "10 200 " ] || { echo "$app: wrong seed counts: $(cat "$out/counts.txt")" >&2; exit 1; }

	docker run -d --name chirper-app --network "$net" --network-alias app \
		--cpus=1 --memory=4g --env-file "$out/app.env" "$(image "$app")" serve >/dev/null
	i=0
	until probe wget -q -O /dev/null --header 'Host: edge' http://app:8000/up 2>/dev/null; do
		i=$((i + 1))
		[ "$i" -lt 60 ] || { echo "$app did not start" >&2; docker logs chirper-app >&2; exit 1; }
		sleep 1
	done
	docker run -d --name chirper-edge --network "$net" --network-alias edge \
		--cpus=2 --memory=1g -v "$here/docker/edge.conf:/etc/nginx/nginx.conf:ro" nginx:1.29-alpine >/dev/null
	sleep 2
	probe wget -q -S -O /dev/null --header 'Accept: application/json' --header 'Accept-Encoding: gzip' \
		http://edge/api/v1/chirps > "$out/preflight-headers.txt" 2>&1
	sleep 10

	cp "$benchmark" "$out/benchmark.js"
	printf '{}\n' > "$out/k6-config.json"
	docker run --rm grafana/k6:2.3.0 version > "$out/k6-version.txt"
	git -C vendor/upstream rev-parse HEAD > "$out/upstream-commit.txt"
	docker image inspect -f '{{.Id}}' "$(image "$app")" > "$out/image.txt"

	date -u +%Y-%m-%dT%H:%M:%S.000Z > "$out/start-utc.txt"
	docker run -d --name chirper-k6 --network "$net" --cpus=2 --memory=8g \
		--ulimit nofile=65536:65536 -u "$(id -u):$(id -g)" -v "$out:/out" -w /out \
		-e K6_WEB_DASHBOARD=true -e K6_WEB_DASHBOARD_PORT=-1 -e K6_WEB_DASHBOARD_PERIOD=1s \
		-e K6_WEB_DASHBOARD_EXPORT=/out/report.html \
		grafana/k6:2.3.0 run --config /out/k6-config.json --include-system-env-vars=false \
		--quiet --no-color --log-output none --summary-mode full \
		--summary-trend-stats 'avg,min,med,max,p(50),p(90),p(95),p(99),p(99.9)' \
		--out json=/out/samples.json.gz \
		--env BASE_URL=http://edge --env PROFILE="$profile" \
		/out/benchmark.js >/dev/null

	# The stats cover the k6 run only, so their peak is the peak of the run.
	docker stats --format '{{.Name}},{{.CPUPerc}},{{.MemUsage}}' \
		chirper-app chirper-mysql chirper-edge chirper-k6 > "$out/stats.raw" 2>/dev/null &
	sampler=$!
	status=$(docker wait chirper-k6)
	date -u +%Y-%m-%dT%H:%M:%S.000Z > "$out/end-utc.txt"
	kill "$sampler" 2>/dev/null || true
	echo "$status" > "$out/k6-exit.txt"
	docker logs chirper-k6 > "$out/summary.txt" 2> "$out/k6-stderr.txt" || true

	docker logs chirper-app > "$out/app.log" 2>&1 || true
	cleanup
	echo "$app $profile: k6 exit $status, $out"
}

{
	echo "date: $(date -u +%Y-%m-%dT%H:%M:%SZ)"
	echo "machine: $(sysctl -n machdep.cpu.brand_string 2>/dev/null || uname -m), $(sysctl -n hw.ncpu 2>/dev/null) cpus, $(($(sysctl -n hw.memsize 2>/dev/null || echo 0) / 1073741824)) GiB"
	echo "docker: $(docker info --format '{{.ServerVersion}}, {{.NCPU}} cpus, {{.MemTotal}} bytes, {{.OSType}}/{{.Architecture}}')"
	echo "upstream: $(git -C vendor/upstream rev-parse HEAD)"
	echo "lararoc: $(git rev-parse HEAD)$(git diff --quiet HEAD -- ../../platform ../../host ../apps/lararoc-chirper || echo " with uncommitted changes")"
	for app in $APPS; do echo "image $app: $(docker image inspect -f '{{.Id}}' "$(image "$app")")"; done
} >> "$results/env.txt"

trap cleanup EXIT
for profile in $PROFILES; do
	for app in $APPS; do
		run_one "$app" "$profile"
	done
done
