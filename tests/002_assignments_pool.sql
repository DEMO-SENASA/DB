BEGIN;
DO $$
DECLARE
  v_user uuid; v_req uuid; v_sp uuid; v_ok boolean; v_last uuid; v_msg text;
BEGIN
  SELECT id INTO v_user FROM users WHERE email = 'admin@senasa.gob.pe';
  INSERT INTO reservation_requests (service, requester_type, user_id, requested_space_id, activity_name, purpose, start_at, end_at)
    SELECT 'ESTACIONAMIENTO','INTERNO',v_user,id,'t','t','2030-01-01 10:00-05','2030-01-01 12:00-05' FROM spaces WHERE code='EST'
    RETURNING id, requested_space_id INTO v_req, v_sp;

  INSERT INTO request_assignments (request_id, space_id, units, start_at, end_at) VALUES (v_req, v_sp, 15, '2030-01-01 10:00-05', '2030-01-01 12:00-05');
  INSERT INTO request_assignments (request_id, space_id, units, start_at, end_at) VALUES (v_req, v_sp, 5, '2030-01-01 11:00-05', '2030-01-01 13:00-05') RETURNING id INTO v_last;
  v_ok := false;
  BEGIN
    INSERT INTO request_assignments (request_id, space_id, units, start_at, end_at) VALUES (v_req, v_sp, 1, '2030-01-01 11:30-05', '2030-01-01 12:30-05');
  EXCEPTION WHEN exclusion_violation THEN
    GET STACKED DIAGNOSTICS v_msg = MESSAGE_TEXT;
    v_ok := (v_msg = 'pool_capacity_exceeded');
  END;
  IF NOT v_ok THEN RAISE EXCEPTION 'debio fallar con pool_capacity_exceeded'; END IF;
  UPDATE request_assignments SET released_at = now() WHERE id = v_last;
  INSERT INTO request_assignments (request_id, space_id, units, start_at, end_at) VALUES (v_req, v_sp, 1, '2030-01-01 11:30-05', '2030-01-01 12:30-05');
END $$;
ROLLBACK;
