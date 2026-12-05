# DB — ReservaEspacios (SENASA)

Migraciones SQL y datos de ejemplo de la base PostgreSQL de ReservaEspacios.

## Estructura

- `migrations/` — archivos `Vxxx__descripcion.sql`, aplicados en orden numérico.
- `seed/` — datos de ejemplo (`*.sql`), idempotentes (`ON CONFLICT DO NOTHING`).
- `scripts/` — `migrate.sh`, `seed.sh`, `reset-local.sh`.

## Convención de migraciones

Nombre `Vxxx__descripcion.sql` (ej. `V002__espacios.sql`). **Nunca se edita una migración ya aplicada**:
`migrate.sh` guarda el sha256 en `schema_migrations` y falla si cambia. Para corregir algo, crea una migración nueva.
Las fechas se guardan como `timestamptz`; la zona de negocio es `America/Lima`.

## Base local

Requiere PostgreSQL local y `psql`. Copia `.env.example` a `.env` si lo necesitas.

```bash
scripts/reset-local.sh                       # recrea reservas_dev
DB_NAME=reservas_test scripts/reset-local.sh # recrea reservas_test
```

`reset-local.sh` borra y recrea la base: solo corre contra localhost y con nombres que empiezan con `reservas_`.
Variables: `ADMIN_URL` (default `postgresql://postgres@localhost:5432/postgres`), `DB_NAME` (default `reservas_dev`).

## Aplicar migraciones (incluido Neon)

```bash
DATABASE_URL='postgresql://...' scripts/migrate.sh   # solo aplica las pendientes
DATABASE_URL='postgresql://...' scripts/seed.sh      # opcional
```
