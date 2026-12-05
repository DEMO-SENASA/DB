BEGIN;
DO $$
DECLARE v_before timestamptz; v_after timestamptz;
BEGIN
  UPDATE spaces SET updated_at = now() - interval '1 day' WHERE code = 'AUD';
  SELECT updated_at INTO v_before FROM spaces WHERE code = 'AUD';
  -- Dentro de una transaccion now() es constante; el trigger debe igualmente reescribir el valor.
  PERFORM pg_sleep(0.01);
  UPDATE spaces SET name = 'Auditorio' WHERE code = 'AUD';
  SELECT updated_at INTO v_after FROM spaces WHERE code = 'AUD';
  IF v_after <= v_before THEN RAISE EXCEPTION 'updated_at no cambio'; END IF;
END $$;
ROLLBACK;
