-- V009: ítems por solicitud (varios espacios) y vehículos del estacionamiento.
CREATE TABLE request_items (
  id         uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  request_id uuid NOT NULL REFERENCES reservation_requests(id) ON DELETE CASCADE,
  space_id   uuid NOT NULL REFERENCES spaces(id),
  units      int NOT NULL DEFAULT 1 CHECK (units > 0),
  created_at timestamptz NOT NULL DEFAULT now(),
  UNIQUE (request_id, space_id)
);
CREATE INDEX request_items_space_idx ON request_items (space_id);
COMMENT ON TABLE request_items IS 'Espacios que pide una solicitud por horas; todos comparten el rango de la solicitud. Hospedaje no usa ítems.';

CREATE TABLE request_vehicles (
  id          uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  request_id  uuid NOT NULL REFERENCES reservation_requests(id) ON DELETE CASCADE,
  plate       text,
  description text,
  created_at  timestamptz NOT NULL DEFAULT now()
);
CREATE INDEX request_vehicles_request_idx ON request_vehicles (request_id);
COMMENT ON TABLE request_vehicles IS 'Placas opcionales del estacionamiento; se anonimizan a las 48 h junto con los huéspedes.';

-- Las solicitudes existentes pasan a tener su ítem.
INSERT INTO request_items (request_id, space_id, units)
  SELECT id, requested_space_id, requested_units FROM reservation_requests
   WHERE requested_space_id IS NOT NULL
ON CONFLICT DO NOTHING;

-- El estacionamiento no admite solicitudes de externos.
UPDATE spaces SET allow_external = false WHERE code = 'EST';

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

  UPDATE request_guests SET full_name = NULL, doc_type = NULL, doc_number = NULL
   WHERE request_id IN (SELECT id FROM _expired)
     AND (full_name IS NOT NULL OR doc_type IS NOT NULL OR doc_number IS NOT NULL);

  UPDATE request_vehicles SET plate = NULL, description = NULL
   WHERE request_id IN (SELECT id FROM _expired)
     AND (plate IS NOT NULL OR description IS NOT NULL);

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
