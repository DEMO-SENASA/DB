-- Se activa (contraseña) en la Fase 2.
INSERT INTO users (email, full_name, org_unit_id)
SELECT 'admin@senasa.gob.pe', 'Administrador del sistema', (SELECT id FROM org_units WHERE code = 'UTI')
ON CONFLICT (email) DO NOTHING;

INSERT INTO user_roles (user_id, role)
SELECT u.id, r FROM users u, unnest(ARRAY['ADMIN','SOLICITANTE']) AS r WHERE u.email = 'admin@senasa.gob.pe'
ON CONFLICT DO NOTHING;
