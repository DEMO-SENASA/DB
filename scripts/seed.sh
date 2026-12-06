#!/usr/bin/env bash
# Aplica seed/*.sql (catálogo, apto para producción) en orden. Con --dev agrega seed/dev/*.sql (solo desarrollo).
# Los seeds deben ser idempotentes.
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
if [[ -f "$ROOT/.env" && -z "${DATABASE_URL:-}" ]]; then
  set -a; . "$ROOT/.env"; set +a
fi
: "${DATABASE_URL:?Falta DATABASE_URL}"

dirs=("$ROOT/seed")
[[ "${1:-}" == "--dev" ]] && dirs+=("$ROOT/seed/dev")

for file in $(for d in "${dirs[@]}"; do find "$d" -maxdepth 1 -name '*.sql' | sort; done); do
  echo "Seed ${file#"$ROOT"/seed/} ..."
  psql "$DATABASE_URL" -X -q -v ON_ERROR_STOP=1 -f "$file"
done
echo "Seeds aplicados."
