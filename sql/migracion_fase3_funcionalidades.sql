-- =============================================================================
-- MIGRACIÓN Fase 3 · Funcionalidades del portal (ejecutar UNA vez, ANTES de desplegar bapi)
--  1. 11 · Trigger "último administrador" sobre portal_permisos (ADMIN_PERSONAL ya se
--     gestiona desde el portal; el portal nunca se queda sin administradores).
--  2. 12 · portal_feature_flags + historial, con DIAS_ADICIONALES (RF22) = true.
-- Idempotente. Todo en una transacción: si algo falla, no se aplica nada.
-- =============================================================================
BEGIN;

-- ── 1. Último administrador ───────────────────────────────────────────────────
CREATE OR REPLACE FUNCTION public.fn_portal_permisos_guard_ultimo_admin()
 RETURNS trigger
 LANGUAGE plpgsql
AS $function$
DECLARE
    restantes integer;
BEGIN
    IF OLD.rol = 'ADMIN_PERSONAL' AND OLD.status
       AND (TG_OP = 'DELETE' OR NEW.rol <> 'ADMIN_PERSONAL' OR NOT NEW.status) THEN
        -- Serializa bajas/degradaciones de administradores dentro de la transacción
        PERFORM pg_advisory_xact_lock(720300101);
        SELECT count(*) INTO restantes
          FROM public.portal_permisos
         WHERE rol = 'ADMIN_PERSONAL'
           AND status
           AND num_empleado <> OLD.num_empleado;
        IF restantes = 0 THEN
            RAISE EXCEPTION 'PORTAL_ULTIMO_ADMIN: el portal no puede quedarse sin administradores';
        END IF;
    END IF;
    RETURN COALESCE(NEW, OLD);
END;
$function$;

DROP TRIGGER IF EXISTS trg_portal_permisos_ultimo_admin ON public.portal_permisos;
CREATE TRIGGER trg_portal_permisos_ultimo_admin
    BEFORE UPDATE OR DELETE ON public.portal_permisos
    FOR EACH ROW EXECUTE FUNCTION public.fn_portal_permisos_guard_ultimo_admin();

-- ── 2. Feature flags ──────────────────────────────────────────────────────────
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

COMMIT;

-- Verificación
SELECT clave, habilitado, actualizado_por, updated_at FROM public.portal_feature_flags;
SELECT num_empleado, rol, puede_ver_bajas, status FROM public.portal_permisos WHERE status ORDER BY rol;
