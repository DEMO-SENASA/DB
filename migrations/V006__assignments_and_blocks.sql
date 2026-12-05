-- V006: asignaciones (ocupación real) y bloqueos de espacios.
CREATE TABLE request_assignments (
  id           uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  request_id   uuid NOT NULL REFERENCES reservation_requests(id) ON DELETE CASCADE,
  space_id     uuid NOT NULL REFERENCES spaces(id),
  units        int NOT NULL DEFAULT 1 CHECK (units > 0),
  start_at     timestamptz NOT NULL,
  end_at       timestamptz NOT NULL,
  period       tstzrange GENERATED ALWAYS AS (tstzrange(start_at, end_at, '[)')) STORED,
  is_exclusive boolean NOT NULL,
  released_at  timestamptz,
  created_by   uuid REFERENCES users(id),
  created_at   timestamptz NOT NULL DEFAULT now(),
  CONSTRAINT ra_end_after_start CHECK (end_at > start_at),
  CONSTRAINT request_assignments_no_overlap
    EXCLUDE USING gist (space_id WITH =, period WITH &&) WHERE (is_exclusive AND released_at IS NULL)
);
CREATE INDEX ra_request_idx ON request_assignments (request_id);
CREATE INDEX ra_space_period_idx ON request_assignments USING gist (space_id, period);
COMMENT ON TABLE request_assignments IS 'OCUPACIÓN REAL de los espacios (se crea al aprobar). La BD impide cruces y exceso de cupo.';
COMMENT ON COLUMN request_assignments.is_exclusive IS 'Se copia de spaces.capacity_mode por trigger; no lo envía el BACK.';
COMMENT ON COLUMN request_assignments.released_at IS 'Si no es nulo, la asignación ya no ocupa el espacio.';

CREATE FUNCTION request_assignments_guard() RETURNS trigger
LANGUAGE plpgsql AS $$
DECLARE
  v_mode text;
  v_capacity int;
  v_used int;
BEGIN
  -- Bloquea la fila del espacio: serializa las asignaciones concurrentes por espacio.
  SELECT capacity_mode, capacity INTO v_mode, v_capacity FROM spaces WHERE id = NEW.space_id FOR UPDATE;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'space_not_found' USING ERRCODE = '23503';
  END IF;

  NEW.is_exclusive := (v_mode = 'EXCLUSIVE');

  IF NEW.is_exclusive THEN
    IF NEW.units <> 1 THEN
      RAISE EXCEPTION 'exclusive_requires_one_unit' USING ERRCODE = '23514';
    END IF;
  ELSIF NEW.released_at IS NULL THEN
    -- (period generada aún no existe en BEFORE: se reconstruye el rango.)
    -- Suma por solapamiento simple: es conservadora (si dos reservas no se cruzan entre sí pero
    -- ambas cruzan la nueva, se cuentan las dos). Aceptable para empezar.
    SELECT COALESCE(sum(units), 0) INTO v_used
      FROM request_assignments
     WHERE space_id = NEW.space_id AND released_at IS NULL
       AND period && tstzrange(NEW.start_at, NEW.end_at, '[)') AND id <> NEW.id;
    IF v_used + NEW.units > v_capacity THEN
      -- Mismo código que la exclusión para que el BACK trate ambos casos como conflicto.
      RAISE EXCEPTION USING ERRCODE = '23P01', MESSAGE = 'pool_capacity_exceeded';
    END IF;
  END IF;
  RETURN NEW;
END $$;

CREATE TRIGGER request_assignments_guard BEFORE INSERT OR UPDATE ON request_assignments
  FOR EACH ROW EXECUTE FUNCTION request_assignments_guard();

CREATE TABLE space_blocks (
  id         uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  space_id   uuid REFERENCES spaces(id),
  start_at   timestamptz NOT NULL,
  end_at     timestamptz NOT NULL,
  period     tstzrange GENERATED ALWAYS AS (tstzrange(start_at, end_at, '[)')) STORED,
  reason     text NOT NULL,
  created_by uuid REFERENCES users(id),
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now(),
  CONSTRAINT sb_end_after_start CHECK (end_at > start_at)
);
CREATE INDEX sb_period_idx ON space_blocks USING gist (period);
COMMENT ON TABLE space_blocks IS 'Bloqueos (mantenimiento, feriados). space_id nulo = todos los espacios.';

CREATE TRIGGER space_blocks_updated_at BEFORE UPDATE ON space_blocks FOR EACH ROW EXECUTE FUNCTION set_updated_at();
