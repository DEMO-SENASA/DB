INSERT INTO org_units (code, name) VALUES
  ('DELYC', 'Dirección Ejecutiva Lima Callao'),
  ('AG-DELYC', 'Área de Gestión - DELYC'),
  ('DSV', 'Dirección de Sanidad Vegetal'),
  ('DSA', 'Dirección de Sanidad Animal'),
  ('DIAIA', 'Dirección de Insumos Agropecuarios e Inocuidad Agroalimentaria'),
  ('OA', 'Oficina de Administración'),
  ('OPDI', 'Oficina de Planeamiento y Desarrollo Institucional'),
  ('UTI', 'Unidad de Tecnologías de la Información')
ON CONFLICT (code) DO NOTHING;
