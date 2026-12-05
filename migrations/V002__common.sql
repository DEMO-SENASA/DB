-- V002: utilidades comunes.
CREATE FUNCTION set_updated_at() RETURNS trigger
LANGUAGE plpgsql AS $$
BEGIN
  NEW.updated_at := clock_timestamp();
  RETURN NEW;
END $$;
COMMENT ON FUNCTION set_updated_at() IS 'Trigger BEFORE UPDATE: actualiza updated_at.';
