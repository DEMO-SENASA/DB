BEGIN;
DO $$
DECLARE
  v_sp uuid; v_old uuid; v_n int;
BEGIN
  -- login_attempts: existe y es único por (correo, ip_hash)
  INSERT INTO login_attempts (email, ip_hash) VALUES ('a@x.com', 'h1');
  BEGIN
    INSERT INTO login_attempts (email, ip_hash) VALUES ('A@x.com', 'h1');
    RAISE EXCEPTION 'login_attempts permitio duplicado';
  EXCEPTION WHEN unique_violation THEN NULL;
  END;

  SELECT id INTO v_sp FROM spaces WHERE code = 'AUD';
  INSERT INTO reservation_requests (service, requester_type, requester_name, requester_email, requester_doc_type, requester_doc_number,
      responsible_name, organization_name, privacy_consent_at, requested_space_id, activity_name, purpose, status, start_at, end_at)
    VALUES ('AUDITORIO','EXTERNO','Ext Viejo','viejo@x.com','DNI','11111111','Resp','Org',now(),v_sp,'t','t','APROBADA',
            now() - interval '3 days 2 hours', now() - interval '3 days')
    RETURNING id INTO v_old;
  INSERT INTO request_guests (request_id, full_name, doc_type, doc_number, organization) VALUES (v_old, 'Inv', 'DNI', '44444444', 'OrgInv');
  INSERT INTO email_outbox (request_id, to_email, template, subject, body_text, payload, status)
    VALUES (v_old, 'viejo@x.com', 't', 's', 'cuerpo', '{"a":1}', 'PENDING');
  INSERT INTO auth_tokens (purpose, token_hash, email, request_id, expires_at)
    VALUES ('GUEST_TRACKING', 'th-viejo', 'viejo@x.com', v_old, now() + interval '1 day');

  IF anonymize_expired_requests('48 hours') <> 1 THEN RAISE EXCEPTION 'debio anonimizar 1'; END IF;
  IF EXISTS (SELECT 1 FROM auth_tokens WHERE request_id = v_old OR email = 'viejo@x.com') THEN
    RAISE EXCEPTION 'quedaron tokens con el correo';
  END IF;
  IF EXISTS (SELECT 1 FROM email_outbox WHERE to_email = 'viejo@x.com') THEN
    RAISE EXCEPTION 'quedo correo en outbox';
  END IF;
  IF NOT EXISTS (SELECT 1 FROM email_outbox WHERE request_id = v_old AND status = 'FAILED'
      AND next_attempt_at = 'infinity' AND body_text IS NULL AND purged_at IS NOT NULL) THEN
    RAISE EXCEPTION 'el outbox PENDING no quedo terminal y purgado';
  END IF;
  IF NOT EXISTS (SELECT 1 FROM reservation_requests WHERE id = v_old AND responsible_name IS NULL AND organization_name IS NULL) THEN
    RAISE EXCEPTION 'responsable/organizacion no anulados';
  END IF;
  IF EXISTS (SELECT 1 FROM request_guests WHERE request_id = v_old AND organization IS NOT NULL) THEN
    RAISE EXCEPTION 'organizacion del huesped no anulada';
  END IF;

  -- purge_guest_codes: solo lo antiguo
  INSERT INTO auth_tokens (purpose, token_hash, email, expires_at, created_at) VALUES
    ('GUEST_EMAIL_CODE', 'c-old', 'g@x.com', now(), now() - interval '2 days'),
    ('GUEST_EMAIL_CODE', 'c-new', 'g@x.com', now() + interval '1 hour', now());
  INSERT INTO email_outbox (to_email, template, subject, body_text, status, created_at) VALUES
    ('g@x.com', 'GUEST_CODE', 's', 'codigo 111111', 'SENT', now() - interval '2 days'),
    ('g@x.com', 'GUEST_CODE', 's', 'codigo 222222', 'PENDING', now());
  v_n := purge_guest_codes('1 day');
  IF v_n <> 1 THEN RAISE EXCEPTION 'debio borrar 1 token, borro %', v_n; END IF;
  IF NOT EXISTS (SELECT 1 FROM auth_tokens WHERE token_hash = 'c-new') OR EXISTS (SELECT 1 FROM auth_tokens WHERE token_hash = 'c-old') THEN
    RAISE EXCEPTION 'purge_guest_codes borro lo equivocado';
  END IF;
  IF (SELECT count(*) FROM email_outbox WHERE template = 'GUEST_CODE' AND purged_at IS NOT NULL) <> 1
     OR NOT EXISTS (SELECT 1 FROM email_outbox WHERE template = 'GUEST_CODE' AND body_text = 'codigo 222222' AND purged_at IS NULL) THEN
    RAISE EXCEPTION 'purga de outbox de codigos incorrecta';
  END IF;
END $$;
ROLLBACK;
