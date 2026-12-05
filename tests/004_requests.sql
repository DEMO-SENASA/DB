BEGIN;
DO $$
DECLARE v_ok boolean; v_sp uuid;
BEGIN
  SELECT id INTO v_sp FROM spaces WHERE code = 'AUD';

  v_ok := false;
  BEGIN
    INSERT INTO reservation_requests (service, requester_type, requester_name, requester_email, requested_space_id, activity_name, purpose, start_at, end_at)
      VALUES ('AUDITORIO','EXTERNO','Ext','e@x.com',v_sp,'t','t','2030-01-01 10:00-05','2030-01-01 12:00-05');
  EXCEPTION WHEN check_violation THEN v_ok := true; END;
  IF NOT v_ok THEN RAISE EXCEPTION 'externo sin documento debio fallar'; END IF;

  INSERT INTO reservation_requests (service, requester_type, requester_name, requester_email, requester_doc_type, requester_doc_number,
      privacy_consent_at, requested_space_id, activity_name, purpose, start_at, end_at)
    VALUES ('AUDITORIO','EXTERNO','Ext','e@x.com','DNI','12345678',now(),v_sp,'t','t','2030-01-01 10:00-05','2030-01-01 12:00-05');

  v_ok := false;
  BEGIN
    INSERT INTO reservation_requests (service, requester_type, requester_name, requester_email, requester_doc_type, requester_doc_number,
        privacy_consent_at, requested_space_id, activity_name, purpose, start_at, end_at)
      VALUES ('HOSPEDAJE','EXTERNO','Ext','e@x.com','DNI','12345678',now(),v_sp,'t','t','2030-01-01 10:00-05','2030-01-02 10:00-05');
  EXCEPTION WHEN check_violation THEN v_ok := true; END;
  IF NOT v_ok THEN RAISE EXCEPTION 'HOSPEDAJE con requested_space_id debio fallar'; END IF;
END $$;
ROLLBACK;
