INSERT INTO spaces (code, name, service, booking_mode, capacity_mode, capacity, location, allow_external, sort_order) VALUES
  ('AUD', 'Auditorio institucional', 'AUDITORIO', 'HOURS', 'EXCLUSIVE', NULL, 'Sede Ate', true, 10),
  ('COC', 'Cocina', 'COCINA', 'HOURS', 'EXCLUSIVE', NULL, 'Sede Ate', false, 20),
  ('COM', 'Comedor', 'COMEDOR', 'HOURS', 'EXCLUSIVE', NULL, 'Sede Ate', false, 30),
  ('EST', 'Estacionamiento', 'ESTACIONAMIENTO', 'HOURS', 'POOL', 20, 'Sede Ate', false, 900)
ON CONFLICT (code) DO NOTHING;

INSERT INTO spaces (code, name, service, booking_mode, capacity_mode, location, allow_external, sort_order)
SELECT 'HAB-' || n, 'Habitación ' || n, 'HOSPEDAJE', 'NIGHTS', 'EXCLUSIVE',
       'Sede Ate - Piso ' || (n / 100), true, 100 + (n / 100 - 2) * 10 + (n % 100)
  FROM unnest(ARRAY[201,202,203,204,205,206,207,208,301,302,303,304,305,306,307,308]) AS n
ON CONFLICT (code) DO NOTHING;
