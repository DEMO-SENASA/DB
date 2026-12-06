#!/usr/bin/env bash
# SOLO LOCAL: recrea la base DB_NAME desde cero y aplica migraciones + seed.
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
ADMIN_URL="${ADMIN_URL:-postgresql://postgres@localhost:5432/postgres}"
DB_NAME="${DB_NAME:-reservas_dev}"

host="${ADMIN_URL#*://}"; host="${host#*@}"; host="${host%%[/?]*}"; host="${host%%:*}"
if [[ "$host" != "localhost" && "$host" != "127.0.0.1" ]]; then
  echo "ERROR: reset-local.sh solo corre contra localhost (host: $host)." >&2; exit 1
fi
if [[ ! "$DB_NAME" =~ ^reservas_[a-z0-9_]+$ ]]; then
  echo "ERROR: DB_NAME debe empezar con 'reservas_' (recibido: $DB_NAME)." >&2; exit 1
fi

psql "$ADMIN_URL" -X -q -v ON_ERROR_STOP=1 -c "DROP DATABASE IF EXISTS \"$DB_NAME\" WITH (FORCE)" -c "CREATE DATABASE \"$DB_NAME\""

base="${ADMIN_URL%%\?*}"; base="${base%/*}"
export DATABASE_URL="$base/$DB_NAME"
"$ROOT/scripts/migrate.sh"
"$ROOT/scripts/seed.sh" --dev
echo "Base $DB_NAME lista."
