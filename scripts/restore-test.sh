#!/usr/bin/env bash
# Restaura un dump en la BD local reservas_restore_test y verifica su integridad.
# Uso: scripts/restore-test.sh [archivo.dump]   (default: el dump más reciente de backups/)
# Solo localhost. Recrea reservas_restore_test; nunca toca otra base.
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
ADMIN_URL="${ADMIN_URL:-postgresql://postgres@localhost:5432/postgres}"
DB_NAME="reservas_restore_test"

host="${ADMIN_URL#*://}"; host="${host#*@}"; host="${host%%[/?]*}"; host="${host%%:*}"
if [[ "$host" != "localhost" && "$host" != "127.0.0.1" ]]; then
  echo "ERROR: restore-test.sh solo corre contra localhost (host: $host)." >&2; exit 1
fi

dump="${1:-$(ls -1t "$ROOT"/backups/reservas-*.dump 2>/dev/null | head -n1 || true)}"
[[ -n "$dump" && -f "$dump" ]] || { echo "ERROR: no hay dump (pasa la ruta o corre scripts/backup.sh)." >&2; exit 1; }
pg_restore --list "$dump" >/dev/null || { echo "ERROR: dump ilegible: $dump" >&2; exit 1; }

base="${ADMIN_URL%%\?*}"; base="${base%/*}"
TARGET="$base/$DB_NAME"

psql "$ADMIN_URL" -X -q -v ON_ERROR_STOP=1 -c "DROP DATABASE IF EXISTS \"$DB_NAME\" WITH (FORCE)" -c "CREATE DATABASE \"$DB_NAME\""
pg_restore --no-owner --no-privileges --exit-on-error -d "$TARGET" "$dump"
echo "Restaurado: $dump -> $DB_NAME"

fail=0
q() { psql "$TARGET" -X -Atq -v ON_ERROR_STOP=1 -c "$1"; }

# 1) schema_migrations: el restaurado debe coincidir con el contenido del dump.
expected_mig="$(pg_restore -f - --data-only -t schema_migrations "$dump" | awk '/^COPY /{c=1;next} /^\\\./{c=0} c' | cut -f1,3 | sort)"
actual_mig="$(q "SELECT version || E'\t' || checksum FROM schema_migrations" | sort)"
if [[ -n "$expected_mig" && "$expected_mig" == "$actual_mig" ]]; then
  echo "OK   schema_migrations ($(echo "$actual_mig" | wc -l) versiones, checksums iguales)"
else
  echo "FAIL schema_migrations distinta de la del dump"; fail=1
fi

# 2) Conteos por tabla: los del dump (filas COPY) contra los restaurados.
printf '\n%-24s %10s %10s\n' tabla dump restaurado
for t in $(q "SELECT tablename FROM pg_tables WHERE schemaname='public' ORDER BY 1"); do
  exp="$(pg_restore -f - --data-only -t "$t" "$dump" | awk '/^COPY /{c=1;next} /^\\\./{c=0} c' | wc -l)"
  act="$(q "SELECT count(*) FROM \"$t\"")"
  mark=""; if [[ "$act" -lt "$exp" ]]; then mark="  <-- FALTAN FILAS"; fail=1; fi
  printf '%-24s %10s %10s%s\n' "$t" "$exp" "$act" "$mark"
done
echo

# 3) Constraints críticos de request_assignments.
for c in request_assignments_no_overlap; do
  ok="$(q "SELECT count(*) FROM pg_constraint WHERE conrelid='request_assignments'::regclass AND conname='$c'")"
  if [[ "$ok" == 1 ]]; then echo "OK   constraint $c"; else echo "FAIL falta constraint $c"; fail=1; fi
done
n_con="$(q "SELECT count(*) FROM pg_constraint WHERE conrelid='request_assignments'::regclass")"
n_trg="$(q "SELECT count(*) FROM pg_trigger WHERE tgrelid='request_assignments'::regclass AND NOT tgisinternal")"
echo "     request_assignments: $n_con constraints, $n_trg triggers de usuario"
[[ "$n_con" -ge 3 && "$n_trg" -ge 1 ]] || { echo "FAIL request_assignments perdió constraints/triggers"; fail=1; }

[[ "$fail" == 0 ]] && echo "Restauración verificada." || { echo "Restauración con errores." >&2; exit 1; }
