INSERT INTO app_settings (key, value, description) VALUES
  ('response_sla_minutes', '180', 'Plazo de respuesta a una solicitud, en minutos.'),
  ('sla_business_hours_only', 'true', 'El plazo de respuesta corre solo dentro del horario de atención.'),
  ('min_advance_minutes', '1440', 'Anticipación mínima para solicitar una reserva, en minutos.'),
  ('cancel_min_minutes', '180', 'Minutos mínimos antes del inicio para poder cancelar.'),
  ('personal_data_retention_hours', '48', 'Horas de retención de datos personales de externos tras finalizar la reserva.'),
  ('default_open_time', '"08:00"', 'Hora de apertura por defecto de los espacios.'),
  ('default_close_time', '"21:00"', 'Hora de cierre por defecto de los espacios.'),
  ('lodging_checkin_time', '"14:00"', 'Hora de ingreso al hospedaje.'),
  ('lodging_checkout_time', '"12:00"', 'Hora de salida del hospedaje.'),
  ('allowed_email_domain', '"senasa.gob.pe"', 'Dominio de correo permitido para usuarios internos.'),
  ('extraordinary_cancel_email', '""', 'Correo al que el solicitante escribe para pedir una cancelación extraordinaria fuera de plazo.')
ON CONFLICT (key) DO NOTHING;
