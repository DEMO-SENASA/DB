#!/usr/bin/env bash
# Respaldo lógico: pg_dump -Fc de DATABASE_URL a backups/reservas-YYYYmmdd-HHMMSS.dump.
# KEEP=N (opcional) conserva solo los N dumps más recientes de la carpeta.
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
if [[ -f "$ROOT/.env" && -z "${DATABASE_URL:-}" ]]; then
  set -a; . "$ROOT/.env"; set +a
fi
: "${DATABASE_URL:?Falta DATABASE_URL}"

dir="$ROOT/backups"
mkdir -p "$dir"; chmod 700 "$dir"
out="$dir/reservas-$(date +%Y%m%d-%H%M%S).dump"

umask 077
pg_dump "$DATABASE_URL" -Fc --no-owner --no-privileges -f "$out"
chmod 600 "$out"

# Verifica que el archivo sea legible y tenga contenido.
n="$(pg_restore --list "$out" | grep -c ' TABLE DATA ' || true)"
if [[ "$n" -lt 1 ]]; then
  echo "ERROR: el dump no contiene tablas con datos: $out" >&2; exit 1
fi
echo "Respaldo OK: $out ($(du -h "$out" | cut -f1), $n tablas)"

if [[ -n "${KEEP:-}" ]]; then
  [[ "$KEEP" =~ ^[0-9]+$ && "$KEEP" -ge 1 ]] || { echo "ERROR: KEEP debe ser un entero >= 1" >&2; exit 1; }
  # Solo borra archivos reservas-*.dump de la carpeta backups/.
  ls -1t "$dir"/reservas-*.dump | tail -n +"$((KEEP + 1))" | while IFS= read -r old; do
    rm -f -- "$old"; echo "Retención: eliminado $(basename "$old")"
  done
fi
