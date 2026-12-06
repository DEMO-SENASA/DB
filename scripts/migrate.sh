#!/usr/bin/env bash
# Aplica las migraciones pendientes de migrations/ en orden numérico.
# Funciona contra cualquier BD (local o remota/Neon): DATABASE_URL completa, p. ej. ...?sslmode=require.
# Con --with-seed aplica después solo los seeds de catálogo (seed/*.sql, nunca seed/dev/).
# No borra ni recrea nada.
set -euo pipefail

WITH_SEED=0
[[ "${1:-}" == "--with-seed" ]] && WITH_SEED=1

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
if [[ -f "$ROOT/.env" && -z "${DATABASE_URL:-}" ]]; then
  set -a; . "$ROOT/.env"; set +a
fi
: "${DATABASE_URL:?Falta DATABASE_URL}"

psql_q() { psql "$DATABASE_URL" -X -q -v ON_ERROR_STOP=1 "$@"; }

psql_q -c "CREATE TABLE IF NOT EXISTS schema_migrations (
  version text PRIMARY KEY,
  filename text NOT NULL,
  checksum text NOT NULL,
  applied_at timestamptz NOT NULL DEFAULT now())"

applied=0
while IFS= read -r file; do
  name="$(basename "$file")"
  version="${name%%__*}"; version="${version#V}"
  version="$((10#$version))"
  sum="$(sha256sum "$file" | cut -d' ' -f1)"
  prev="$(psql_q -Atc "SELECT checksum FROM schema_migrations WHERE version = '$version'")"
  if [[ -n "$prev" ]]; then
    if [[ "$prev" != "$sum" ]]; then
      echo "ERROR: $name ya fue aplicada y su contenido cambió (checksum distinto). No edites migraciones aplicadas; crea una nueva." >&2
      exit 1
    fi
    continue
  fi
  echo "Aplicando $name ..."
  psql "$DATABASE_URL" -X -q -v ON_ERROR_STOP=1 --single-transaction -f "$file"
  psql_q -c "INSERT INTO schema_migrations (version, filename, checksum) VALUES ('$version', '$name', '$sum')"
  applied=$((applied + 1))
done < <(find "$ROOT/migrations" -maxdepth 1 -name 'V[0-9]*__*.sql' | sort -V)

echo "Migraciones aplicadas: $applied"

if [[ "$WITH_SEED" == 1 ]]; then "$ROOT/scripts/seed.sh"; fi
