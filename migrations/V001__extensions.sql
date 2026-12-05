-- V001: extensiones base.
-- Las fechas se guardan como timestamptz (UTC internamente); la zona de negocio es America/Lima.
CREATE EXTENSION IF NOT EXISTS pgcrypto;
CREATE EXTENSION IF NOT EXISTS btree_gist;
CREATE EXTENSION IF NOT EXISTS citext;
