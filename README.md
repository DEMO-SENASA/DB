# DB — ReservaEspacios (SENASA)

Migraciones SQL y datos de ejemplo de la base PostgreSQL de ReservaEspacios.

## Estructura

- `migrations/` — archivos `Vxxx__descripcion.sql`, aplicados en orden numérico.
- `seed/` — catálogo base (`*.sql`), idempotente y apto para producción. `seed/dev/` — solo desarrollo (usuario admin de ejemplo).
- `scripts/` — `migrate.sh`, `seed.sh`, `reset-local.sh`, `test.sh`, `backup.sh`, `restore-test.sh`.
- `tests/` — pruebas SQL (`NNN_*.sql`), cada una en una transacción con ROLLBACK.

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
DATABASE_URL='postgresql://...?sslmode=require' scripts/migrate.sh              # solo migraciones pendientes
DATABASE_URL='postgresql://...?sslmode=require' scripts/migrate.sh --with-seed  # + seeds de catálogo (seed/*.sql)
scripts/seed.sh --dev                                                           # catálogo + seed/dev (solo local)
```

`migrate.sh` usa la `DATABASE_URL` completa (sin asumir localhost), nunca borra datos y es repetible. Solo
`reset-local.sh` borra, y rechaza cualquier host que no sea localhost o BD que no empiece con `reservas_`.

## Producción (Neon)

1. Crear un proyecto en Neon (PostgreSQL 16+, región cercana al BACK en Render) y la base `reservas`.
2. Crear un rol propio para la aplicación (no usar el rol propietario por defecto en el BACK si se puede evitar).
3. Copiar la cadena de conexión con `?sslmode=require` (Neon exige SSL). Para migraciones usar la conexión directa
   (sin pooler); el BACK puede usar la del pooler.
4. Aplicar el esquema y el catálogo mínimo (espacios, tipos de actividad, unidades orgánicas, parámetros):
   `DATABASE_URL='postgresql://...?sslmode=require' scripts/migrate.sh --with-seed`
5. El usuario administrador **no** está en los seeds de producción: se crea con el comando del BACK (con su
   contraseña definida por el operador). `seed/dev/` nunca se aplica con `--with-seed`.

## Respaldo y restauración

```bash
DATABASE_URL='postgresql://...?sslmode=require' KEEP=14 scripts/backup.sh   # backups/reservas-AAAAmmdd-HHMMSS.dump
scripts/restore-test.sh [backups/archivo.dump]                              # prueba en reservas_restore_test (local)
```

- `backup.sh` hace `pg_dump -Fc`, verifica el archivo con `pg_restore --list`, lo deja con permisos 600 y, si se
  indica `KEEP=N`, conserva solo los N más recientes. `backups/` está ignorada por git: contiene datos personales,
  guardarla cifrada y fuera del repo.
- `restore-test.sh` (solo localhost) restaura el dump, compara `schema_migrations` y conteos por tabla, y comprueba
  que `request_assignments` conserve sus constraints y triggers. Sale con error si algo falla. Conviene correrlo
  periódicamente: un respaldo no probado no es un respaldo.
- Neon además ofrece restauración puntual (point-in-time) según el plan contratado; úsala para volver a un instante
  reciente y deja `backup.sh` como copia independiente.

## Modelo de datos

**Regla central: la ocupación vive en `request_assignments`.** Una solicitud no ocupa nada hasta que se aprueba y se crean sus asignaciones. La BD garantiza sin cruces en espacios `EXCLUSIVE` (constraint `request_assignments_no_overlap`) y sin superar el cupo en espacios `POOL` (trigger; error `23P01` con mensaje `pool_capacity_exceeded`). El cupo POOL se valida por **pico real** de ocupación (no por suma simple de las asignaciones que se cruzan), igual que la disponibilidad que calcula la API.

| Tabla | Para qué sirve |
|---|---|
| `org_units` | Unidades orgánicas de SENASA |
| `users`, `user_roles` | Usuarios internos (@senasa.gob.pe) y sus roles |
| `auth_tokens` | Tokens/códigos de un solo uso (solo hashes) |
| `app_settings` | Parámetros globales editables |
| `spaces` | Espacios reservables, con override de parámetros |
| `activity_types` | Tipos de actividad y prioridad por servicio |
| `reservation_requests` | Solicitudes (internas y de invitados externos) |
| `request_guests` | Huéspedes/invitados de una solicitud |
| `request_items` | Espacios que pide una solicitud por horas (comparten su rango) |
| `request_vehicles` | Placas opcionales del estacionamiento (se anonimizan a las 48 h) |
| `request_events` | Bitácora de cada solicitud |
| `request_assignments` | Ocupación real (espacio, unidades, periodo) |
| `space_blocks` | Bloqueos por mantenimiento o feriados |
| `email_outbox` | Cola de correos salientes |

`anonymize_expired_requests(interval)` anonimiza datos personales de solicitudes resueltas tras el plazo de retención; el BACK la invoca periódicamente.

## Pruebas

```bash
DB_NAME=reservas_test scripts/reset-local.sh
DATABASE_URL=postgresql://postgres@localhost:5432/reservas_test scripts/test.sh
```
