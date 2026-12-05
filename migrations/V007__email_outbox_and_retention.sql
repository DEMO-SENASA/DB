-- V007: cola de correos y retención de datos personales.
CREATE TABLE email_outbox (
  id              uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  request_id      uuid REFERENCES reservation_requests(id) ON DELETE SET NULL,
  to_email        citext NOT NULL,
  template        text NOT NULL,
  subject         text NOT NULL,
  body_html       text,
  body_text       text,
  payload         jsonb NOT NULL DEFAULT '{}',
  status          text NOT NULL DEFAULT 'PENDING' CHECK (status IN ('PENDING','SENDING','SENT','FAILED')),
  attempts        int NOT NULL DEFAULT 0,
  next_attempt_at timestamptz NOT NULL DEFAULT now(),
  last_error      text,
  sent_at         timestamptz,
  purged_at       timestamptz,
  created_at      timestamptz NOT NULL DEFAULT now(),
  updated_at      timestamptz NOT NULL DEFAULT now()
);
CREATE INDEX email_outbox_due_idx ON email_outbox (next_attempt_at) WHERE status IN ('PENDING','FAILED');
CREATE INDEX email_outbox_request_idx ON email_outbox (request_id);
COMMENT ON TABLE email_outbox IS 'Cola de correos salientes (patrón outbox).';
COMMENT ON COLUMN email_outbox.purged_at IS 'Momento en que se purgó el contenido por retención de datos.';

CREATE TRIGGER email_outbox_updated_at BEFORE UPDATE ON email_outbox FOR EACH ROW EXECUTE FUNCTION set_updated_at();

CREATE FUNCTION anonymize_expired_requests(p_retention interval) RETURNS int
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

  UPDATE request_guests SET full_name = NULL, doc_type = NULL, doc_number = NULL
   WHERE request_id IN (SELECT id FROM _expired)
     AND (full_name IS NOT NULL OR doc_type IS NOT NULL OR doc_number IS NOT NULL);

  DELETE FROM _expired WHERE requester_type <> 'EXTERNO' OR anonymized_at IS NOT NULL;

  UPDATE reservation_requests
     SET requester_name = '[anonimizado]', requester_email = NULL, requester_phone = NULL,
         requester_doc_type = NULL, requester_doc_number = NULL, notes = NULL, anonymized_at = now()
   WHERE id IN (SELECT id FROM _expired);

  UPDATE email_outbox
     SET body_html = NULL, body_text = NULL, payload = '{}', to_email = 'anonimizado@invalid', purged_at = now()
   WHERE status = 'SENT' AND purged_at IS NULL AND request_id IN (SELECT id FROM _expired);

  INSERT INTO request_events (request_id, action, actor_type, reason)
    SELECT id, 'ANONYMIZED', 'SYSTEM', 'Retención de datos personales vencida' FROM _expired;

  SELECT count(*) INTO v_count FROM _expired;
  DROP TABLE _expired;
  RETURN v_count;
END $$;
COMMENT ON FUNCTION anonymize_expired_requests(interval) IS
  'Anonimiza datos personales de solicitudes externas resueltas tras el plazo de retención. Devuelve cuántas.';
