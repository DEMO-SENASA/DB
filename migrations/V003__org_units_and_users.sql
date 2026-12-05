-- V003: unidades orgánicas, usuarios internos, roles y tokens de autenticación.
CREATE TABLE org_units (
  id         uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  code       text NOT NULL UNIQUE,
  name       text NOT NULL,
  active     boolean NOT NULL DEFAULT true,
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now()
);
COMMENT ON TABLE org_units IS 'Unidades orgánicas de SENASA (editables por el ADMIN).';

CREATE TABLE users (
  id                uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  email             citext NOT NULL UNIQUE CHECK (email ~* '^[^@\s]+@senasa\.gob\.pe$'),
  full_name         text NOT NULL,
  org_unit_id       uuid REFERENCES org_units(id),
  position          text,
  phone             text,
  password_hash     text,
  status            text NOT NULL DEFAULT 'PENDING_ACTIVATION'
                    CHECK (status IN ('PENDING_ACTIVATION','ACTIVE','DISABLED')),
  failed_login_count int NOT NULL DEFAULT 0,
  locked_until      timestamptz,
  last_login_at     timestamptz,
  created_at        timestamptz NOT NULL DEFAULT now(),
  updated_at        timestamptz NOT NULL DEFAULT now(),
  CONSTRAINT users_active_requires_password CHECK (status <> 'ACTIVE' OR password_hash IS NOT NULL)
);
COMMENT ON TABLE users IS 'Usuarios internos (correo @senasa.gob.pe). Los externos no tienen cuenta.';
COMMENT ON COLUMN users.password_hash IS 'Hash de la contraseña; nulo hasta activar la cuenta.';
COMMENT ON COLUMN users.failed_login_count IS 'Intentos fallidos consecutivos de inicio de sesión.';
COMMENT ON COLUMN users.locked_until IS 'Bloqueo temporal por intentos fallidos.';

CREATE TABLE user_roles (
  user_id    uuid NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  role       text NOT NULL CHECK (role IN ('SOLICITANTE','REVISOR','APROBADOR','ADMIN')),
  granted_by uuid REFERENCES users(id),
  granted_at timestamptz NOT NULL DEFAULT now(),
  PRIMARY KEY (user_id, role)
);
COMMENT ON TABLE user_roles IS 'Roles por usuario. REVISOR = Área de Gestión; APROBADOR = DELYC.';

CREATE TABLE auth_tokens (
  id         uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  purpose    text NOT NULL CHECK (purpose IN ('ACTIVATION','PASSWORD_RESET','GUEST_EMAIL_CODE','GUEST_TRACKING')),
  token_hash text NOT NULL UNIQUE,
  user_id    uuid REFERENCES users(id) ON DELETE CASCADE,
  email      citext,
  request_id uuid, -- FK a reservation_requests se agrega en V005
  attempts   int NOT NULL DEFAULT 0,
  expires_at timestamptz NOT NULL,
  used_at    timestamptz,
  created_at timestamptz NOT NULL DEFAULT now(),
  CONSTRAINT auth_tokens_subject CHECK (user_id IS NOT NULL OR email IS NOT NULL)
);
CREATE INDEX auth_tokens_email_purpose_idx ON auth_tokens (email, purpose);
COMMENT ON TABLE auth_tokens IS 'Tokens y códigos de un solo uso. Solo se guardan hashes, nunca el valor en claro.';
COMMENT ON COLUMN auth_tokens.attempts IS 'Intentos de verificación realizados (límite en el BACK).';

CREATE TRIGGER org_units_updated_at BEFORE UPDATE ON org_units FOR EACH ROW EXECUTE FUNCTION set_updated_at();
CREATE TRIGGER users_updated_at BEFORE UPDATE ON users FOR EACH ROW EXECUTE FUNCTION set_updated_at();
