BEGIN;
DO $$
DECLARE
  v_aud uuid; v_com uuid; v_est uuid; v_r uuid; v_old uuid; v_pend uuid; v_n int;
BEGIN
  SELECT id INTO v_aud FROM spaces WHERE code = 'AUD';
  SELECT id INTO v_com FROM spaces WHERE code = 'COM';
  SELECT id INTO v_est FROM spaces WHERE code = 'EST';

  IF (SELECT allow_external FROM spaces WHERE code = 'EST') THEN RAISE EXCEPTION 'EST no debe permitir externos'; END IF;

  INSERT INTO reservation_requests (service, requester_type, requester_name, requester_email, requester_doc_type, requester_doc_number,
      privacy_consent_at, requested_space_id, requested_units, activity_name, purpose, start_at, end_at)
    VALUES ('AUDITORIO','EXTERNO','Ext','e@x.com','DNI','55555555',now(),v_aud,1,'t','t', now() + interval '2 days', now() + interval '2 days 2 hours')
    RETURNING id INTO v_r;

  -- Backfill: la sentencia inserta el ítem faltante y no duplica al repetirse.
  INSERT INTO request_items (request_id, space_id, units)
    SELECT id, requested_space_id, requested_units FROM reservation_requests WHERE id = v_r
  ON CONFLICT DO NOTHING;
  INSERT INTO request_items (request_id, space_id, units)
    SELECT id, requested_space_id, requested_units FROM reservation_requests WHERE id = v_r
  ON CONFLICT DO NOTHING;
  IF (SELECT count(*) FROM request_items WHERE request_id = v_r) <> 1 THEN RAISE EXCEPTION 'backfill duplico o no inserto'; END IF;

  -- Todas las solicitudes con espacio tienen ítem.
  IF EXISTS (SELECT 1 FROM reservation_requests r WHERE requested_space_id IS NOT NULL
      AND NOT EXISTS (SELECT 1 FROM request_items i WHERE i.request_id = r.id AND i.space_id = r.requested_space_id)) THEN
    RAISE EXCEPTION 'hay solicitudes sin item';
  END IF;

  -- Unicidad (request, space).
  BEGIN
    INSERT INTO request_items (request_id, space_id) VALUES (v_r, v_aud);
    RAISE EXCEPTION 'debio fallar el item duplicado';
  EXCEPTION WHEN unique_violation THEN NULL;
  END;
  INSERT INTO request_items (request_id, space_id, units) VALUES (v_r, v_com, 1);

  -- units > 0.
  BEGIN
    INSERT INTO request_items (request_id, space_id, units) VALUES (v_r, v_est, 0);
    RAISE EXCEPTION 'debio fallar units = 0';
  EXCEPTION WHEN check_violation THEN NULL;
  END;

  -- Borrar la solicitud borra ítems y vehículos.
  INSERT INTO request_vehicles (request_id, plate, description) VALUES (v_r, 'ABC123', 'auto');
  DELETE FROM reservation_requests WHERE id = v_r;
  IF EXISTS (SELECT 1 FROM request_items WHERE request_id = v_r) OR EXISTS (SELECT 1 FROM request_vehicles WHERE request_id = v_r) THEN
    RAISE EXCEPTION 'el cascade no borro items/vehiculos';
  END IF;

  -- Anonimización de placas.
  INSERT INTO reservation_requests (service, requester_type, requester_name, requester_email, requester_doc_type, requester_doc_number,
      privacy_consent_at, requested_space_id, activity_name, purpose, status, start_at, end_at)
    VALUES ('AUDITORIO','EXTERNO','Ext Viejo','v@x.com','DNI','11111111',now(),v_aud,'t','t','APROBADA', now() - interval '3 days 2 hours', now() - interval '3 days')
    RETURNING id INTO v_old;
  INSERT INTO reservation_requests (service, requester_type, requester_name, requester_email, requester_doc_type, requester_doc_number,
      privacy_consent_at, requested_space_id, activity_name, purpose, start_at, end_at)
    VALUES ('AUDITORIO','EXTERNO','Ext Pend','p@x.com','DNI','33333333',now(),v_aud,'t','t', now() - interval '5 days', now() - interval '4 days')
    RETURNING id INTO v_pend;
  INSERT INTO request_vehicles (request_id, plate, description) VALUES (v_old, 'AAA111', 'camioneta'), (v_pend, 'BBB222', 'moto');

  v_n := anonymize_expired_requests('48 hours');
  IF v_n <> 1 THEN RAISE EXCEPTION 'debio anonimizar 1, anonimizo %', v_n; END IF;
  IF EXISTS (SELECT 1 FROM request_vehicles WHERE request_id = v_old AND (plate IS NOT NULL OR description IS NOT NULL)) THEN
    RAISE EXCEPTION 'las placas vencidas no se anonimizaron';
  END IF;
  IF NOT EXISTS (SELECT 1 FROM request_vehicles WHERE request_id = v_pend AND plate = 'BBB222' AND description = 'moto') THEN
    RAISE EXCEPTION 'se anonimizo una solicitud pendiente';
  END IF;
END $$;
ROLLBACK;
