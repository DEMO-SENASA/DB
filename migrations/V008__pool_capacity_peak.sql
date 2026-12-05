-- V008: el cupo POOL se valida por PICO REAL de ocupación.
-- Reemplaza la versión conservadora de request_assignments_guard() (V006), que sumaba las units de
-- todas las asignaciones que cruzaban el rango nuevo aunque no coincidieran entre sí en el tiempo.
-- El máximo de uso dentro del rango nuevo se alcanza en su inicio o en el inicio de alguna asignación
-- existente que empieza dentro de él; solo se evalúan esos puntos.
CREATE OR REPLACE FUNCTION request_assignments_guard() RETURNS trigger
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
    -- Pico de uso dentro de [NEW.start_at, NEW.end_at): puntos candidatos = inicio nuevo y los
    -- inicios de asignaciones activas que empiezan dentro del rango; uso(p) = suma de units activas
    -- (sin contar la propia fila) con start_at <= p < end_at.
    SELECT COALESCE(max(u.used), 0) INTO v_used
      FROM (
        SELECT p.at,
               (SELECT COALESCE(sum(a.units), 0)
                  FROM request_assignments a
                 WHERE a.space_id = NEW.space_id AND a.released_at IS NULL AND a.id <> NEW.id
                   AND a.start_at <= p.at AND p.at < a.end_at) AS used
          FROM (
            SELECT NEW.start_at AS at
            UNION
            SELECT s.start_at
              FROM request_assignments s
             WHERE s.space_id = NEW.space_id AND s.released_at IS NULL AND s.id <> NEW.id
               AND s.start_at > NEW.start_at AND s.start_at < NEW.end_at
          ) p
      ) u;
    IF v_used + NEW.units > v_capacity THEN
      -- Mismo código que la exclusión para que el BACK trate ambos casos como conflicto.
      RAISE EXCEPTION USING ERRCODE = '23P01', MESSAGE = 'pool_capacity_exceeded';
    END IF;
  END IF;
  RETURN NEW;
END $$;

COMMENT ON FUNCTION request_assignments_guard() IS 'Asigna is_exclusive y valida cupo POOL por pico real de ocupación (V008).';
