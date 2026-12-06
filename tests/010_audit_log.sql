BEGIN;
DO $$
DECLARE v_id uuid;
BEGIN
  INSERT INTO audit_log (actor_label, action, entity, entity_id, changes)
    VALUES ('sistema', 'SETTING_UPDATED', 'settings', 'x', '{"before":1,"after":2}')
    RETURNING id INTO v_id;
  IF NOT EXISTS (SELECT 1 FROM audit_log WHERE id = v_id AND created_at IS NOT NULL) THEN
    RAISE EXCEPTION 'no inserto';
  END IF;

  BEGIN
    UPDATE audit_log SET actor_label = 'otro' WHERE id = v_id;
    RAISE EXCEPTION 'debio fallar el UPDATE';
  EXCEPTION WHEN raise_exception THEN
    IF SQLERRM LIKE 'debio fallar%' THEN RAISE; END IF;
  END;

  BEGIN
    DELETE FROM audit_log WHERE id = v_id;
    RAISE EXCEPTION 'debio fallar el DELETE';
  EXCEPTION WHEN raise_exception THEN
    IF SQLERRM LIKE 'debio fallar%' THEN RAISE; END IF;
  END;

  BEGIN
    INSERT INTO audit_log (actor_label, action, entity) VALUES ('sistema', 'NOPE', 'x');
    RAISE EXCEPTION 'debio fallar el CHECK de action';
  EXCEPTION WHEN check_violation THEN NULL;
  END;
END $$;
ROLLBACK;
