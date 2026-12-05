-- V005: solicitudes de reserva, invitados y bitácora de eventos.
CREATE SEQUENCE reservation_code_seq;

CREATE TABLE reservation_requests (
  id                 uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  code               text NOT NULL UNIQUE DEFAULT (
    'RES-' || to_char(now() AT TIME ZONE 'America/Lima', 'YYYY') || '-' || lpad(nextval('reservation_code_seq')::text, 5, '0')),
  service            text NOT NULL CHECK (service IN ('AUDITORIO','COCINA','COMEDOR','HOSPEDAJE','ESTACIONAMIENTO')),
  requester_type     text NOT NULL CHECK (requester_type IN ('INTERNO','EXTERNO')),
  user_id            uuid REFERENCES users(id),
  requester_name     text,
  requester_email    citext,
  requester_phone    text,
  requester_doc_type text CHECK (requester_doc_type IN ('DNI','CE','RUC','PASAPORTE')),
  requester_doc_number text,
  organization_name  text,
  org_unit_id        uuid REFERENCES org_units(id),
  responsible_name   text,
  activity_name      text NOT NULL,
  purpose            text NOT NULL,
  activity_type      text REFERENCES activity_types(code),
  attendees          int CHECK (attendees > 0),
  external_participation boolean NOT NULL DEFAULT false,
  notes              text,
  requested_space_id uuid REFERENCES spaces(id),
  requested_units    int NOT NULL DEFAULT 1 CHECK (requested_units > 0),
  start_at           timestamptz NOT NULL,
  end_at             timestamptz NOT NULL,
  period             tstzrange GENERATED ALWAYS AS (tstzrange(start_at, end_at, '[)')) STORED,
  status             text NOT NULL DEFAULT 'PENDIENTE'
                     CHECK (status IN ('PENDIENTE','EN_REVISION','OBSERVADA','DERIVADA','APROBADA','RECHAZADA','CANCELADA')),
  submitted_at       timestamptz NOT NULL DEFAULT now(),
  response_due_at    timestamptz,
  decided_at         timestamptz,
  decided_by         uuid REFERENCES users(id),
  decision_reason    text,
  cancelled_at       timestamptz,
  cancel_reason      text,
  privacy_consent_at timestamptz,
  anonymized_at      timestamptz,
  created_at         timestamptz NOT NULL DEFAULT now(),
  updated_at         timestamptz NOT NULL DEFAULT now(),
  CONSTRAINT rr_end_after_start CHECK (end_at > start_at),
  CONSTRAINT rr_internal_has_user CHECK (requester_type <> 'INTERNO' OR user_id IS NOT NULL),
  CONSTRAINT rr_external_data CHECK (requester_type <> 'EXTERNO' OR (
    user_id IS NULL AND (
      anonymized_at IS NOT NULL OR (
        requester_name IS NOT NULL AND requester_email IS NOT NULL AND requester_doc_type IS NOT NULL
        AND requester_doc_number IS NOT NULL AND privacy_consent_at IS NOT NULL)))),
  CONSTRAINT rr_lodging_space CHECK ((service = 'HOSPEDAJE') = (requested_space_id IS NULL)),
  CONSTRAINT rr_rejected_reason CHECK (status <> 'RECHAZADA' OR decision_reason IS NOT NULL),
  CONSTRAINT rr_cancelled_data CHECK (status <> 'CANCELADA' OR (cancelled_at IS NOT NULL AND cancel_reason IS NOT NULL))
);
CREATE INDEX rr_status_due_idx ON reservation_requests (status, response_due_at);
CREATE INDEX rr_space_start_idx ON reservation_requests (requested_space_id, start_at);
CREATE INDEX rr_user_idx ON reservation_requests (user_id);
CREATE INDEX rr_email_idx ON reservation_requests (requester_email);
CREATE INDEX rr_period_idx ON reservation_requests USING gist (period);
COMMENT ON TABLE reservation_requests IS 'Solicitudes de reserva. NO representan ocupación: la ocupación vive en request_assignments.';
COMMENT ON COLUMN reservation_requests.code IS 'Código legible RES-AAAA-00001 (año en America/Lima).';
COMMENT ON COLUMN reservation_requests.requested_space_id IS 'Espacio pedido; nulo en HOSPEDAJE (el revisor asigna habitaciones).';
COMMENT ON COLUMN reservation_requests.requested_units IS 'Unidades pedidas (plazas de estacionamiento, habitaciones de hospedaje).';
COMMENT ON COLUMN reservation_requests.org_unit_id IS 'Unidad interna solicitante o unidad que respalda al externo.';
COMMENT ON COLUMN reservation_requests.response_due_at IS 'Fecha límite de respuesta (SLA).';
COMMENT ON COLUMN reservation_requests.privacy_consent_at IS 'Aceptación del tratamiento de datos personales (externos).';
COMMENT ON COLUMN reservation_requests.anonymized_at IS 'Momento en que se anonimizaron los datos personales del externo.';

CREATE TABLE request_guests (
  id         uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  request_id uuid NOT NULL REFERENCES reservation_requests(id) ON DELETE CASCADE,
  full_name  text,
  doc_type   text,
  doc_number text,
  organization text,
  created_at timestamptz NOT NULL DEFAULT now()
);
CREATE INDEX request_guests_request_idx ON request_guests (request_id);
COMMENT ON TABLE request_guests IS 'Huéspedes/invitados declarados en una solicitud (datos personales sujetos a retención).';

CREATE TABLE request_events (
  id            bigserial PRIMARY KEY,
  request_id    uuid NOT NULL REFERENCES reservation_requests(id) ON DELETE CASCADE,
  action        text NOT NULL CHECK (action IN ('CREATED','REVIEW_STARTED','OBSERVED','RESUBMITTED','FORWARDED',
                  'APPROVED','REJECTED','CANCELLED','RESCHEDULED','ASSIGNED','ANONYMIZED')),
  from_status   text,
  to_status     text,
  actor_type    text NOT NULL CHECK (actor_type IN ('USER','GUEST','SYSTEM')),
  actor_user_id uuid REFERENCES users(id),
  reason        text,
  metadata      jsonb NOT NULL DEFAULT '{}',
  created_at    timestamptz NOT NULL DEFAULT now()
);
CREATE INDEX request_events_request_idx ON request_events (request_id, created_at);
COMMENT ON TABLE request_events IS 'Bitácora de cambios de una solicitud. No debe contener datos personales.';

ALTER TABLE auth_tokens
  ADD CONSTRAINT auth_tokens_request_fk FOREIGN KEY (request_id) REFERENCES reservation_requests(id) ON DELETE CASCADE;

CREATE TRIGGER reservation_requests_updated_at BEFORE UPDATE ON reservation_requests
  FOR EACH ROW EXECUTE FUNCTION set_updated_at();
