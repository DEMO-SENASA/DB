BEGIN;
DO $$
DECLARE v_code text; v_user uuid;
BEGIN
  SELECT id INTO v_user FROM users WHERE email = 'admin@senasa.gob.pe';
  INSERT INTO reservation_requests (service, requester_type, user_id, activity_name, purpose, start_at, end_at)
    VALUES ('HOSPEDAJE','INTERNO',v_user,'t','t','2030-01-01 10:00-05','2030-01-02 10:00-05') RETURNING code INTO v_code;
  IF v_code !~ '^RES-[0-9]{4}-[0-9]{5}$' THEN RAISE EXCEPTION 'formato de code invalido: %', v_code; END IF;
END $$;
ROLLBACK;
