-- V013: endurecimiento de autenticación (límite de intentos de login) y purga de datos residuales.
CREATE TABLE login_attempts (
  id                uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  email             citext NOT NULL,
  ip_hash           text NOT NULL,
  failed_count      int NOT NULL DEFAULT 0,
  window_started_at timestamptz NOT NULL DEFAULT now(),
  locked_until      timestamptz,
  created_at        timestamptz NOT NULL DEFAULT now(),
  updated_at        timestamptz NOT NULL DEFAULT now(),
  UNIQUE (email, ip_hash)
);
CREATE INDEX login_attempts_email_idx ON login_attempts (email);
CREATE INDEX login_attempts_updated_idx ON login_attempts (updated_at);
COMMENT ON TABLE login_attempts IS 'Intentos fallidos de login por (correo, IP). ip_hash es un HMAC calculado en el BACK; nunca la IP en claro.';
CREATE TRIGGER login_attempts_updated_at BEFORE UPDATE ON login_attempts FOR EACH ROW EXECUTE FUNCTION set_updated_at();

CREATE OR REPLACE FUNCTION anonymize_expired_requests(p_retention interval) RETURNS int
LANGUAGE plpgsql AS $$
DECLARE
  v_count int;
BEGIN
  -- Solo solicitudes resueltas (nunca PENDIENTE/EN_REVISION/OBSERVADA/DERIVADA) cuyo fin + retención ya pasó.
  CREATE TEMP TABLE _expired ON COMMIT DROP AS
    SELECT id, requester_type, anonymized_at
      FROM reservation_requests
     WHERE status IN ('APROBADA','RECHAZADA','CANCELADA')
       AND (CASE WHEN status IN ('RECHAZADA','CANCELADA') THEN coalesce(decided_at, cancelled_at) ELSE end_at END)
           + p_retention < now();

  UPDATE request_guests SET full_name = NULL, doc_type = NULL, doc_number = NULL, organization = NULL
   WHERE request_id IN (SELECT id FROM _expired)
     AND (full_name IS NOT NULL OR doc_type IS NOT NULL OR doc_number IS NOT NULL OR organization IS NOT NULL);

  UPDATE request_vehicles SET plate = NULL, description = NULL
   WHERE request_id IN (SELECT id FROM _expired)
     AND (plate IS NOT NULL OR description IS NOT NULL);

  DELETE FROM _expired WHERE requester_type <> 'EXTERNO' OR anonymized_at IS NOT NULL;

  UPDATE reservation_requests
     SET requester_name = '[anonimizado]', requester_email = NULL, requester_phone = NULL,
         requester_doc_type = NULL, requester_doc_number = NULL, notes = NULL,
         responsible_name = NULL, organization_name = NULL, anonymized_at = now()
   WHERE id IN (SELECT id FROM _expired);

  -- Se purga todo correo de la solicitud, sin importar su estado. Los no enviados pasan a estado terminal
  -- (FAILED con next_attempt_at = infinity, igual que al agotar reintentos) para que el worker no los reenvíe.
  UPDATE email_outbox
     SET body_html = NULL, body_text = NULL, payload = '{}', to_email = 'anonimizado@invalid', purged_at = now(),
         status = CASE WHEN status = 'SENT' THEN 'SENT' ELSE 'FAILED' END,
         next_attempt_at = CASE WHEN status = 'SENT' THEN next_attempt_at ELSE 'infinity'::timestamptz END,
         last_error = CASE WHEN status = 'SENT' THEN last_error ELSE 'Purgado por retención de datos' END
   WHERE purged_at IS NULL AND request_id IN (SELECT id FROM _expired);

  -- Tokens de seguimiento de solicitudes ya anonimizadas (borrado autorizado).
  DELETE FROM auth_tokens WHERE request_id IN (SELECT id FROM _expired);

  INSERT INTO request_events (request_id, action, actor_type, reason)
    SELECT id, 'ANONYMIZED', 'SYSTEM', 'Retención de datos personales vencida' FROM _expired;

  SELECT count(*) INTO v_count FROM _expired;
  DROP TABLE _expired;
  RETURN v_count;
END $$;

CREATE FUNCTION purge_guest_codes(p_age interval) RETURNS integer
LANGUAGE plpgsql AS $$
DECLARE
  v_count integer;
BEGIN
  DELETE FROM auth_tokens WHERE purpose = 'GUEST_EMAIL_CODE' AND created_at < now() - p_age;
  GET DIAGNOSTICS v_count = ROW_COUNT;

  UPDATE email_outbox
     SET body_html = NULL, body_text = NULL, payload = '{}', to_email = 'anonimizado@invalid', purged_at = now(),
         status = CASE WHEN status = 'SENT' THEN 'SENT' ELSE 'FAILED' END,
         next_attempt_at = CASE WHEN status = 'SENT' THEN next_attempt_at ELSE 'infinity'::timestamptz END,
         last_error = CASE WHEN status = 'SENT' THEN last_error ELSE 'Purgado por retención de datos' END
   WHERE template = 'GUEST_CODE' AND purged_at IS NULL AND created_at < now() - p_age;

  RETURN v_count;
END $$;
COMMENT ON FUNCTION purge_guest_codes(interval) IS
  'Borra códigos de verificación de invitados y purga sus correos con más de p_age de antigüedad. Devuelve tokens borrados.';
