-- V011: parámetro global con el correo para pedir cancelaciones extraordinarias.
INSERT INTO app_settings (key, value, description) VALUES
  ('extraordinary_cancel_email', '""', 'Correo al que el solicitante escribe para pedir una cancelación extraordinaria fuera de plazo.')
ON CONFLICT (key) DO NOTHING;
