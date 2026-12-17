
-- =============================================================================
-- 12 · TABLAS public.portal_feature_flags y public.portal_feature_flags_historial
-- Usada por: sapi-vacaciones feature-flags (GET/PUT /feature-flags)
-- Interruptores globales de funcionalidades del portal (Fase 3). Idempotente.
--
-- Los gestiona ADMIN_PERSONAL desde el portal (pantalla "Funcionalidades",
-- permiso FEATURE_FLAGS_WRITE). Las claves SOLO se crean por SQL; la API solo
-- prende/apaga las existentes.
--
--   DIAS_ADICIONALES (RF22) · false → la web oculta "Días adicionales" y bapi
--                                     rechaza POST /vacations/balance/add (409).
--
-- Si la fila no existe, bapi la trata como APAGADA (falla cerrado): correr este
-- script ANTES de desplegar bapi.
-- =============================================================================

CREATE TABLE IF NOT EXISTS public.portal_feature_flags (
    clave varchar(50) NOT NULL,
    habilitado boolean DEFAULT true NOT NULL,
    descripcion varchar(255),
    actualizado_por varchar(50),
    fecha_alta timestamp DEFAULT now() NOT NULL,
    updated_at timestamp DEFAULT now() NOT NULL,
    CONSTRAINT portal_feature_flags_pkey PRIMARY KEY (clave),
    CONSTRAINT portal_feature_flags_clave_check CHECK (clave ~ '^[A-Z][A-Z0-9_]{1,49}$')
);

CREATE OR REPLACE FUNCTION public.fn_update_portal_feature_flags_timestamp()
 RETURNS trigger
 LANGUAGE plpgsql
AS $function$
BEGIN
    NEW.updated_at = NOW();
    RETURN NEW;
END;
$function$;

DROP TRIGGER IF EXISTS trg_portal_feature_flags_updated_at ON public.portal_feature_flags;
CREATE TRIGGER trg_portal_feature_flags_updated_at BEFORE UPDATE ON public.portal_feature_flags FOR EACH ROW EXECUTE FUNCTION fn_update_portal_feature_flags_timestamp();

-- -----------------------------------------------------------------------------
-- Historial de cambios (quién / cuándo). Evidencia de RF22 CP-03.
-- -----------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS public.portal_feature_flags_historial (
    id bigserial NOT NULL,
    clave varchar(50) NOT NULL,
    habilitado_anterior boolean,
    habilitado_nuevo boolean NOT NULL,
    actualizado_por varchar(50),
    fecha timestamp DEFAULT now() NOT NULL,
    CONSTRAINT portal_feature_flags_historial_pkey PRIMARY KEY (id)
);

CREATE INDEX IF NOT EXISTS idx_portal_ff_hist_clave_fecha ON public.portal_feature_flags_historial USING btree (clave, fecha DESC);

CREATE OR REPLACE FUNCTION public.fn_portal_feature_flags_historial()
 RETURNS trigger
 LANGUAGE plpgsql
AS $function$
BEGIN
    IF OLD.habilitado IS DISTINCT FROM NEW.habilitado THEN
        INSERT INTO public.portal_feature_flags_historial (clave, habilitado_anterior, habilitado_nuevo, actualizado_por)
        VALUES (NEW.clave, OLD.habilitado, NEW.habilitado, NEW.actualizado_por);
    END IF;
    RETURN NEW;
END;
$function$;

DROP TRIGGER IF EXISTS trg_portal_feature_flags_historial ON public.portal_feature_flags;
CREATE TRIGGER trg_portal_feature_flags_historial AFTER UPDATE ON public.portal_feature_flags FOR EACH ROW EXECUTE FUNCTION fn_portal_feature_flags_historial();

-- -----------------------------------------------------------------------------
-- Catálogo inicial (no pisa valores existentes)
-- -----------------------------------------------------------------------------
INSERT INTO public.portal_feature_flags (clave, habilitado, descripcion, actualizado_por)
VALUES ('DIAS_ADICIONALES', true, 'RF22 · Días adicionales por el jefe (web y Colaborapp)', 'ALTA_INICIAL')
ON CONFLICT (clave) DO NOTHING;
