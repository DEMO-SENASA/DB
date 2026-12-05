BEGIN;
DO $$
DECLARE
  v_sp uuid; v_old uuid; v_recent uuid; v_pend uuid; v_n int;
BEGIN
  SELECT id INTO v_sp FROM spaces WHERE code = 'AUD';
  INSERT INTO reservation_requests (service, requester_type, requester_name, requester_email, requester_doc_type, requester_doc_number,
      privacy_consent_at, requested_space_id, activity_name, purpose, status, start_at, end_at)
    VALUES ('AUDITORIO','EXTERNO','Ext Viejo','v@x.com','DNI','11111111',now(),v_sp,'t','t','APROBADA', now() - interval '3 days 2 hours', now() - interval '3 days')
    RETURNING id INTO v_old;
  INSERT INTO reservation_requests (service, requester_type, requester_name, requester_email, requester_doc_type, requester_doc_number,
      privacy_consent_at, requested_space_id, activity_name, purpose, status, start_at, end_at)
    VALUES ('AUDITORIO','EXTERNO','Ext Reciente','r@x.com','DNI','22222222',now(),v_sp,'t','t','APROBADA', now() - interval '3 hours', now() - interval '1 hour')
    RETURNING id INTO v_recent;
  INSERT INTO reservation_requests (service, requester_type, requester_name, requester_email, requester_doc_type, requester_doc_number,
      privacy_consent_at, requested_space_id, activity_name, purpose, start_at, end_at)
    VALUES ('AUDITORIO','EXTERNO','Ext Pend','p@x.com','DNI','33333333',now(),v_sp,'t','t', now() - interval '5 days', now() - interval '4 days')
    RETURNING id INTO v_pend;

  INSERT INTO request_guests (request_id, full_name, doc_type, doc_number) VALUES (v_old, 'Invitado', 'DNI', '44444444');
  INSERT INTO email_outbox (request_id, to_email, template, subject, body_text, payload, status)
    VALUES (v_old, 'v@x.com', 't', 's', 'cuerpo', '{"a":1}', 'SENT');

  v_n := anonymize_expired_requests('48 hours');
  IF v_n <> 1 THEN RAISE EXCEPTION 'debio anonimizar 1, anonimizo %', v_n; END IF;

  IF NOT EXISTS (SELECT 1 FROM reservation_requests WHERE id = v_old AND anonymized_at IS NOT NULL
      AND requester_name = '[anonimizado]' AND requester_email IS NULL AND requester_doc_number IS NULL) THEN
    RAISE EXCEPTION 'la solicitud vieja no quedo anonimizada';
  END IF;
  IF EXISTS (SELECT 1 FROM request_guests WHERE request_id = v_old AND (full_name IS NOT NULL OR doc_number IS NOT NULL)) THEN
    RAISE EXCEPTION 'el huesped no se anonimizo';
  END IF;
  IF NOT EXISTS (SELECT 1 FROM email_outbox WHERE request_id = v_old AND body_text IS NULL AND purged_at IS NOT NULL
      AND to_email = 'anonimizado@invalid' AND payload = '{}') THEN
    RAISE EXCEPTION 'el correo SENT no se purgo';
  END IF;
  IF NOT EXISTS (SELECT 1 FROM request_events WHERE request_id = v_old AND action = 'ANONYMIZED' AND actor_type = 'SYSTEM') THEN
    RAISE EXCEPTION 'falta el evento ANONYMIZED';
  END IF;
  IF EXISTS (SELECT 1 FROM reservation_requests WHERE id IN (v_recent, v_pend) AND anonymized_at IS NOT NULL) THEN
    RAISE EXCEPTION 'se anonimizaron solicitudes que no correspondian';
  END IF;
  IF anonymize_expired_requests('48 hours') <> 0 THEN RAISE EXCEPTION 'no es idempotente'; END IF;
END $$;
ROLLBACK;
