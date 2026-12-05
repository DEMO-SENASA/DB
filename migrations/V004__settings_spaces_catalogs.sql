-- V004: parámetros, espacios y catálogo de tipos de actividad.
CREATE TABLE app_settings (
  key         text PRIMARY KEY,
  value       jsonb NOT NULL,
  description text NOT NULL,
  updated_by  uuid REFERENCES users(id),
  updated_at  timestamptz NOT NULL DEFAULT now()
);
COMMENT ON TABLE app_settings IS 'Parámetros globales editables. Los espacios pueden tener override.';

CREATE TABLE spaces (
  id                  uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  code                text NOT NULL UNIQUE,
  name                text NOT NULL,
  service             text NOT NULL CHECK (service IN ('AUDITORIO','COCINA','COMEDOR','HOSPEDAJE','ESTACIONAMIENTO')),
  booking_mode        text NOT NULL CHECK (booking_mode IN ('HOURS','NIGHTS')),
  capacity_mode       text NOT NULL CHECK (capacity_mode IN ('EXCLUSIVE','POOL')),
  capacity            int CHECK (capacity > 0),
  location            text,
  description         text,
  photo_url           text,
  allow_external      boolean NOT NULL DEFAULT false,
  active              boolean NOT NULL DEFAULT true,
  open_time           time,
  close_time          time,
  min_advance_minutes int,
  response_sla_minutes int,
  cancel_min_minutes  int,
  sort_order          int NOT NULL DEFAULT 0,
  created_at          timestamptz NOT NULL DEFAULT now(),
  updated_at          timestamptz NOT NULL DEFAULT now(),
  CONSTRAINT spaces_pool_requires_capacity CHECK (capacity_mode <> 'POOL' OR capacity IS NOT NULL),
  CONSTRAINT spaces_lodging_by_nights CHECK ((service = 'HOSPEDAJE') = (booking_mode = 'NIGHTS')),
  CONSTRAINT spaces_open_before_close CHECK (open_time IS NULL OR close_time IS NULL OR open_time < close_time)
);
COMMENT ON TABLE spaces IS 'Espacios reservables (una fila por habitación; un cupo para estacionamiento).';
COMMENT ON COLUMN spaces.booking_mode IS 'HOURS = por horas; NIGHTS = por noches (hospedaje).';
COMMENT ON COLUMN spaces.capacity_mode IS 'EXCLUSIVE = uso exclusivo sin cruces; POOL = cupo de capacity unidades.';
COMMENT ON COLUMN spaces.capacity IS 'Unidades del cupo (obligatorio en POOL).';
COMMENT ON COLUMN spaces.allow_external IS 'Permite solicitudes de invitados externos.';
COMMENT ON COLUMN spaces.open_time IS 'Override del horario de apertura; nulo = usar el global.';
COMMENT ON COLUMN spaces.close_time IS 'Override del horario de cierre; nulo = usar el global.';
COMMENT ON COLUMN spaces.min_advance_minutes IS 'Override de anticipación mínima; nulo = global.';
COMMENT ON COLUMN spaces.response_sla_minutes IS 'Override del plazo de respuesta; nulo = global.';
COMMENT ON COLUMN spaces.cancel_min_minutes IS 'Override de minutos mínimos antes del inicio para cancelar; nulo = global.';

CREATE TABLE activity_types (
  code     text PRIMARY KEY,
  service  text NOT NULL CHECK (service IN ('AUDITORIO','COCINA','COMEDOR','HOSPEDAJE','ESTACIONAMIENTO')),
  label    text NOT NULL,
  priority int NOT NULL,
  active   boolean NOT NULL DEFAULT true
);
COMMENT ON TABLE activity_types IS 'Tipos de actividad por servicio, con prioridad según el procedimiento.';
COMMENT ON COLUMN activity_types.priority IS '1 = máxima prioridad.';

CREATE TRIGGER spaces_updated_at BEFORE UPDATE ON spaces FOR EACH ROW EXECUTE FUNCTION set_updated_at();
CREATE TRIGGER app_settings_updated_at BEFORE UPDATE ON app_settings FOR EACH ROW EXECUTE FUNCTION set_updated_at();
