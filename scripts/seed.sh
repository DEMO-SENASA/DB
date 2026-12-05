#!/usr/bin/env bash
# Aplica seed/*.sql en orden. Los seeds deben ser idempotentes.
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
if [[ -f "$ROOT/.env" && -z "${DATABASE_URL:-}" ]]; then
  set -a; . "$ROOT/.env"; set +a
fi
: "${DATABASE_URL:?Falta DATABASE_URL}"

for file in $(find "$ROOT/seed" -maxdepth 1 -name '*.sql' | sort); do
  echo "Seed $(basename "$file") ..."
  psql "$DATABASE_URL" -X -q -v ON_ERROR_STOP=1 -f "$file"
done
echo "Seeds aplicados."
