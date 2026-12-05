# DB — ReservaEspacios (SENASA)

Migraciones SQL y datos de ejemplo de la base PostgreSQL de ReservaEspacios.

## Estructura

- `migrations/` — archivos `Vxxx__descripcion.sql`, aplicados en orden numérico.
- `seed/` — datos de ejemplo (`*.sql`), idempotentes (`ON CONFLICT DO NOTHING`).
- `scripts/` — `migrate.sh`, `seed.sh`, `reset-local.sh`, `test.sh`.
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
DATABASE_URL='postgresql://...' scripts/migrate.sh   # solo aplica las pendientes
DATABASE_URL='postgresql://...' scripts/seed.sh      # opcional
```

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
