-- =============================================================================
-- MIGRACIÓN Fase 2 (ejecutar UNA vez en Supabase → SQL Editor)
--  1. Crea public.portal_permisos (08) e inserta el admin inicial (90000001 es un valor de EJEMPLO:
--     sustitúyelo por el número de empleado real del administrador antes de ejecutar).
--  2. Elimina las tablas de la otra IA que no se usan (todas vacías al 2026-11-20).
--  3. Recrea public.documentos_portal con el diseño de 09 (sin FK a portal_usuarios).
-- Todo en una transacción: si algo falla, no se aplica nada.
-- =============================================================================
BEGIN;

-- 1. portal_permisos
CREATE TABLE IF NOT EXISTS public.portal_permisos (
    num_empleado varchar(50) NOT NULL,
    person_id varchar(50),
    nombre_persona varchar(255),
    rol varchar(30) NOT NULL,
    puede_ver_bajas boolean DEFAULT false NOT NULL,
    status boolean DEFAULT true NOT NULL,
    otorgado_por varchar(50),
    fecha_alta timestamp DEFAULT now() NOT NULL,
    updated_at timestamp DEFAULT now() NOT NULL,
    CONSTRAINT portal_permisos_pkey PRIMARY KEY (num_empleado),
    CONSTRAINT portal_permisos_rol_check CHECK (rol IN ('ADMIN_PERSONAL', 'LIQUIDACIONES'))
);

CREATE OR REPLACE FUNCTION public.fn_update_portal_permisos_timestamp()
 RETURNS trigger LANGUAGE plpgsql AS $function$
BEGIN
    NEW.updated_at = NOW();
    RETURN NEW;
END;
$function$;

DROP TRIGGER IF EXISTS trg_portal_permisos_updated_at ON public.portal_permisos;
CREATE TRIGGER trg_portal_permisos_updated_at BEFORE UPDATE ON public.portal_permisos FOR EACH ROW EXECUTE FUNCTION fn_update_portal_permisos_timestamp();
CREATE INDEX IF NOT EXISTS idx_portal_permisos_rol_status ON public.portal_permisos USING btree (rol, status);
CREATE INDEX IF NOT EXISTS idx_portal_permisos_person_id ON public.portal_permisos USING btree (person_id);

-- Admin de pruebas con todos los accesos
INSERT INTO public.portal_permisos (num_empleado, nombre_persona, rol, puede_ver_bajas, status, otorgado_por)
VALUES ('90000001', 'Empleado 90000001', 'ADMIN_PERSONAL', true, true, 'ALTA_INICIAL')
ON CONFLICT (num_empleado) DO UPDATE
   SET rol = 'ADMIN_PERSONAL', puede_ver_bajas = true, status = true;

-- 2. Tablas de la otra IA que no se usan
DROP TABLE IF EXISTS public.portal_permisos_bajas;
DROP TABLE IF EXISTS public.documentos_portal;
DROP TABLE IF EXISTS public.portal_usuarios;
DROP TABLE IF EXISTS public.portal_autoapproval;
DROP TABLE IF EXISTS public.portal_aprobadores;
DROP TABLE IF EXISTS public.portal_request_routing;

-- 3. documentos_portal (rediseñada)
CREATE TABLE IF NOT EXISTS public.documentos_portal (
    codigo varchar(30) NOT NULL,
    contenido bytea NOT NULL,
    nombre_archivo varchar(255) NOT NULL,
    mime_type varchar(100) DEFAULT 'application/pdf' NOT NULL,
    tamano_bytes integer NOT NULL,
    sha256 varchar(64) NOT NULL,
    version bigint DEFAULT 1 NOT NULL,
    actualizado_por varchar(50) NOT NULL,
    actualizado_en timestamp DEFAULT now() NOT NULL,
    CONSTRAINT documentos_portal_pkey PRIMARY KEY (codigo),
    CONSTRAINT documentos_portal_codigo_check CHECK (codigo IN ('LINEAMIENTOS')),
    CONSTRAINT documentos_portal_mime_check CHECK (mime_type = 'application/pdf'),
    CONSTRAINT documentos_portal_tamano_check CHECK (tamano_bytes > 0 AND tamano_bytes <= 20971520)
);

CREATE OR REPLACE FUNCTION public.fn_update_documentos_portal_timestamp()
 RETURNS trigger LANGUAGE plpgsql AS $function$
BEGIN
    NEW.actualizado_en = NOW();
    RETURN NEW;
END;
$function$;

DROP TRIGGER IF EXISTS trg_documentos_portal_actualizado_en ON public.documentos_portal;
CREATE TRIGGER trg_documentos_portal_actualizado_en BEFORE UPDATE ON public.documentos_portal FOR EACH ROW EXECUTE FUNCTION fn_update_documentos_portal_timestamp();

COMMIT;

-- Verificación
SELECT num_empleado, rol, puede_ver_bajas, status FROM public.portal_permisos;
