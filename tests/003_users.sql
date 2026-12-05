BEGIN;
DO $$
DECLARE v_ok boolean;
BEGIN
  v_ok := false;
  BEGIN INSERT INTO users (email, full_name) VALUES ('x@gmail.com', 'X');
  EXCEPTION WHEN check_violation THEN v_ok := true; END;
  IF NOT v_ok THEN RAISE EXCEPTION 'correo no institucional debio fallar'; END IF;

  v_ok := false;
  BEGIN INSERT INTO users (email, full_name, status) VALUES ('a@senasa.gob.pe', 'A', 'ACTIVE');
  EXCEPTION WHEN check_violation THEN v_ok := true; END;
  IF NOT v_ok THEN RAISE EXCEPTION 'ACTIVE sin password_hash debio fallar'; END IF;

  INSERT INTO users (email, full_name, status, password_hash) VALUES ('B@SENASA.gob.pe', 'B', 'ACTIVE', 'h');
END $$;
ROLLBACK;
