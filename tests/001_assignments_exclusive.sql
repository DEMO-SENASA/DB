BEGIN;
DO $$
DECLARE
  v_user uuid; v_req uuid; v_sp uuid; v_ok boolean;
BEGIN
  SELECT id INTO v_user FROM users WHERE email = 'admin@senasa.gob.pe';
  INSERT INTO reservation_requests (service, requester_type, user_id, activity_name, purpose, start_at, end_at)
    VALUES ('HOSPEDAJE','INTERNO',v_user,'t','t','2030-01-01 10:00-05','2030-01-02 10:00-05') RETURNING id INTO v_req;
  SELECT id INTO v_sp FROM spaces WHERE code = 'HAB-201';

  INSERT INTO request_assignments (request_id, space_id, start_at, end_at) VALUES (v_req, v_sp, '2030-01-01 10:00-05', '2030-01-01 12:00-05');
  -- Cruce: debe fallar.
  v_ok := false;
  BEGIN
    INSERT INTO request_assignments (request_id, space_id, start_at, end_at) VALUES (v_req, v_sp, '2030-01-01 11:00-05', '2030-01-01 13:00-05');
  EXCEPTION WHEN exclusion_violation THEN v_ok := true; END;
  IF NOT v_ok THEN RAISE EXCEPTION 'el cruce en espacio exclusivo debio fallar'; END IF;
  -- Contigua: pasa.
  INSERT INTO request_assignments (request_id, space_id, start_at, end_at) VALUES (v_req, v_sp, '2030-01-01 12:00-05', '2030-01-01 14:00-05');
  -- Liberada no bloquea; y se puede reusar su rango.
  UPDATE request_assignments SET released_at = now() WHERE space_id = v_sp AND start_at = '2030-01-01 10:00-05';
  INSERT INTO request_assignments (request_id, space_id, start_at, end_at) VALUES (v_req, v_sp, '2030-01-01 10:00-05', '2030-01-01 12:00-05');
  IF NOT (SELECT is_exclusive FROM request_assignments WHERE space_id = v_sp LIMIT 1) THEN
    RAISE EXCEPTION 'is_exclusive debio copiarse como true';
  END IF;
END $$;
ROLLBACK;
