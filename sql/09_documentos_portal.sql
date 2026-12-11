-- =============================================================================
-- 09 · TABLA public.documentos_portal
-- Usada por: sapi-vacaciones guidelines (GET metadata / GET PDF / PUT con If-Match)
-- Documento de Lineamientos (RF12-14). Un registro por código. Idempotente.
--
-- version  : se incrementa en cada PUT; el cliente manda If-Match: <version>
--            para no pisar una carga concurrente (412 si no coincide).
-- actualizado_por : num_empleado de quien subió el archivo (sin FK; el portal no
--            registra a todos los empleados).
-- =============================================================================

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
 RETURNS trigger
 LANGUAGE plpgsql
AS $function$
BEGIN
    NEW.actualizado_en = NOW();
    RETURN NEW;
END;
$function$;

DROP TRIGGER IF EXISTS trg_documentos_portal_actualizado_en ON public.documentos_portal;
CREATE TRIGGER trg_documentos_portal_actualizado_en BEFORE UPDATE ON public.documentos_portal FOR EACH ROW EXECUTE FUNCTION fn_update_documentos_portal_timestamp();
