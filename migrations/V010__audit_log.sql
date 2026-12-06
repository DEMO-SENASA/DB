-- Auditoría de cambios administrativos (el flujo de solicitudes vive en request_events).
-- Tabla inmutable: solo inserción. Por eso no lleva updated_at.
CREATE TABLE audit_log (
  id            uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  created_at    timestamptz NOT NULL DEFAULT now(),
  actor_user_id uuid NULL REFERENCES users(id) ON DELETE SET NULL,
  actor_label   text NOT NULL,
  action        text NOT NULL,
  entity        text NOT NULL,
  entity_id     text NULL,
  changes       jsonb NOT NULL DEFAULT '{}'::jsonb,
  ip_hash       text NULL,
  CONSTRAINT audit_log_action_check CHECK (action IN (
    'SETTING_UPDATED','SPACE_UPDATED','BLOCK_CREATED','BLOCK_UPDATED','BLOCK_DELETED',
    'ORG_UNIT_CREATED','ORG_UNIT_UPDATED','USER_CREATED','USER_UPDATED',
    'USER_ROLES_CHANGED','USER_DEACTIVATED','USER_ACTIVATED'))
);

CREATE INDEX audit_log_created_at_idx ON audit_log (created_at DESC);
CREATE INDEX audit_log_entity_idx ON audit_log (entity, entity_id);
CREATE INDEX audit_log_actor_idx ON audit_log (actor_user_id);

COMMENT ON COLUMN audit_log.changes IS 'Antes/después del cambio; sin datos personales de externos.';
COMMENT ON COLUMN audit_log.ip_hash IS 'Hash de la IP; nunca la IP en claro.';

CREATE FUNCTION audit_log_immutable() RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN
  RAISE EXCEPTION 'audit_log es de solo inserción (% no permitido)', TG_OP;
END;
$$;

CREATE TRIGGER audit_log_no_update_delete
  BEFORE UPDATE OR DELETE ON audit_log
  FOR EACH ROW EXECUTE FUNCTION audit_log_immutable();
