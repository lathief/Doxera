#!/usr/bin/env bash
# Terapkan db/schema.sql dan db/search.sql ke PostgreSQL 18 sementara, lalu
# jalankan db/design-checks.sql. Container dihapus setelah selesai.
set -euo pipefail
cd "$(dirname "$0")"
name=doxera-design-check
image=${POSTGRES_IMAGE:-postgres:18}

docker rm -f "$name" >/dev/null 2>&1 || true
trap 'docker rm -f "$name" >/dev/null 2>&1 || true' EXIT
docker run -d --name "$name" -e POSTGRES_PASSWORD=check -e POSTGRES_DB=doxera "$image" >/dev/null

for _ in $(seq 1 60); do
    docker exec "$name" psql -U postgres -d doxera -Atqc 'select 1' >/dev/null 2>&1 && break
    sleep 1
done

psql() { docker exec -i "$name" psql -v ON_ERROR_STOP=1 -X -q -U postgres -d doxera "$@"; }
echo "CREATE ROLE doxera_api LOGIN PASSWORD 'check';" | psql
psql < schema.sql
psql < search.sql
psql < design-checks.sql
