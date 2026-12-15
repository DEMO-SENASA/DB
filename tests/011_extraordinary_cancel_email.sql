BEGIN;
DO $$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM app_settings WHERE key = 'extraordinary_cancel_email') THEN
    RAISE EXCEPTION 'falta el parametro extraordinary_cancel_email';
  END IF;
END $$;
ROLLBACK;
