BEGIN;
DO $$
BEGIN
  IF to_regclass('public.revoked_sessions') IS NULL THEN RAISE EXCEPTION 'falta revoked_sessions'; END IF;
  IF NOT EXISTS (SELECT 1 FROM information_schema.columns
                 WHERE table_name = 'users' AND column_name = 'sessions_valid_after' AND is_nullable = 'YES') THEN
    RAISE EXCEPTION 'falta users.sessions_valid_after nullable';
  END IF;

  INSERT INTO revoked_sessions (sid, expires_at) VALUES ('00000000-0000-0000-0000-0000000000a1', now() + interval '1 hour');

  BEGIN
    INSERT INTO revoked_sessions (sid, expires_at) VALUES ('00000000-0000-0000-0000-0000000000a1', now());
    RAISE EXCEPTION 'debio fallar la PK';
  EXCEPTION WHEN unique_violation THEN NULL;
  END;

  BEGIN
    INSERT INTO revoked_sessions (sid, expires_at) VALUES ('00000000-0000-0000-0000-0000000000a2', NULL);
    RAISE EXCEPTION 'debio fallar el NOT NULL de expires_at';
  EXCEPTION WHEN not_null_violation THEN NULL;
  END;
END $$;
ROLLBACK;
