-- Revocación de sesiones: lista de sesiones cerradas (logout) y corte global por usuario.
CREATE TABLE revoked_sessions (
  sid        uuid PRIMARY KEY,
  expires_at timestamptz NOT NULL,
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now()
);

-- Para purgar las filas cuyo token ya expiró.
CREATE INDEX revoked_sessions_expires_at_idx ON revoked_sessions (expires_at);

COMMENT ON TABLE revoked_sessions IS 'Sesiones (sid del JWT) cerradas antes de expirar; se purgan al vencer expires_at.';

CREATE TRIGGER revoked_sessions_updated_at BEFORE UPDATE ON revoked_sessions FOR EACH ROW EXECUTE FUNCTION set_updated_at();

ALTER TABLE users ADD COLUMN sessions_valid_after timestamptz NULL;
COMMENT ON COLUMN users.sessions_valid_after IS 'Sesiones iniciadas antes de este instante quedan inválidas.';
