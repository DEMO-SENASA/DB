#!/usr/bin/env bash
# Corre tests/*.sql contra DATABASE_URL (default: reservas_test). Cada archivo hace ROLLBACK.
set -uo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
DATABASE_URL="${DATABASE_URL:-postgresql://postgres@localhost:5432/reservas_test}"

fail=0
for file in $(find "$ROOT/tests" -maxdepth 1 -name '*.sql' | sort); do
  name="$(basename "$file")"
  if out="$(psql "$DATABASE_URL" -X -q -v ON_ERROR_STOP=1 -f "$file" 2>&1)"; then
    echo "OK   $name"
  else
    echo "FAIL $name"; echo "$out" | tail -15; fail=1
  fi
done
exit $fail
