BEGIN;
DO $$
DECLARE
  v_user uuid; v_req uuid; v_sp uuid; v_id uuid;
  d text := '2030-02-01 ';
BEGIN
  SELECT id INTO v_user FROM users WHERE email = 'admin@senasa.gob.pe';
  INSERT INTO reservation_requests (service, requester_type, user_id, requested_space_id, activity_name, purpose, start_at, end_at)
    SELECT 'ESTACIONAMIENTO','INTERNO',v_user,id,'t','t','2030-02-01 07:00-05','2030-02-01 14:00-05' FROM spaces WHERE code='EST'
    RETURNING id, requested_space_id INTO v_req, v_sp;

  -- A=[08,10) 15 y B=[11,13) 15
  INSERT INTO request_assignments (request_id, space_id, units, start_at, end_at) VALUES
    (v_req, v_sp, 15, (d||'08:00-05')::timestamptz, (d||'10:00-05')::timestamptz),
    (v_req, v_sp, 15, (d||'11:00-05')::timestamptz, (d||'13:00-05')::timestamptz);

  -- C=[09,12) 5 pasa (pico 20)
  INSERT INTO request_assignments (request_id, space_id, units, start_at, end_at)
    VALUES (v_req, v_sp, 5, (d||'09:00-05')::timestamptz, (d||'12:00-05')::timestamptz) RETURNING id INTO v_id;
  -- Se retira C para probar los demás casos.
  UPDATE request_assignments SET released_at = now() WHERE id = v_id;

  -- D=[09,12) 6 falla
  BEGIN
    INSERT INTO request_assignments (request_id, space_id, units, start_at, end_at)
      VALUES (v_req, v_sp, 6, (d||'09:00-05')::timestamptz, (d||'12:00-05')::timestamptz);
    RAISE EXCEPTION 'D debio fallar';
  EXCEPTION WHEN exclusion_violation THEN NULL; END;

  -- C'=[07,14) 5 pasa; 6 falla
  INSERT INTO request_assignments (request_id, space_id, units, start_at, end_at)
    VALUES (v_req, v_sp, 5, (d||'07:00-05')::timestamptz, (d||'14:00-05')::timestamptz) RETURNING id INTO v_id;
  UPDATE request_assignments SET released_at = now() WHERE id = v_id;
  BEGIN
    INSERT INTO request_assignments (request_id, space_id, units, start_at, end_at)
      VALUES (v_req, v_sp, 6, (d||'07:00-05')::timestamptz, (d||'14:00-05')::timestamptz);
    RAISE EXCEPTION 'C'' de 6 debio fallar';
  EXCEPTION WHEN exclusion_violation THEN NULL; END;

  -- Contiguas (rango semiabierto): [13,15) 20 y [15,17) 20 pasan
  INSERT INTO request_assignments (request_id, space_id, units, start_at, end_at) VALUES
    (v_req, v_sp, 20, (d||'13:00-05')::timestamptz, (d||'15:00-05')::timestamptz),
    (v_req, v_sp, 20, (d||'15:00-05')::timestamptz, (d||'17:00-05')::timestamptz);

  -- UPDATE: ampliar una asignación de 5 a [09,12) valida igual y no se cuenta a sí misma
  INSERT INTO request_assignments (request_id, space_id, units, start_at, end_at)
    VALUES (v_req, v_sp, 5, (d||'09:00-05')::timestamptz, (d||'09:30-05')::timestamptz) RETURNING id INTO v_id;
  UPDATE request_assignments SET end_at = (d||'12:00-05')::timestamptz WHERE id = v_id;  -- pico 20: pasa
  BEGIN
    UPDATE request_assignments SET units = 6 WHERE id = v_id;  -- pico 21: falla
    RAISE EXCEPTION 'UPDATE a 6 debio fallar';
  EXCEPTION WHEN exclusion_violation THEN NULL; END;

  -- Liberada no cuenta: con A liberada, 6 en [09,12) cabe junto a la de 5 (11+... B=15 + 5 + 0)
  UPDATE request_assignments SET released_at = now()
   WHERE space_id = v_sp AND units = 15 AND start_at = (d||'11:00-05')::timestamptz;
  INSERT INTO request_assignments (request_id, space_id, units, start_at, end_at)
    VALUES (v_req, v_sp, 15, (d||'11:00-05')::timestamptz, (d||'12:00-05')::timestamptz);
END $$;
ROLLBACK;
