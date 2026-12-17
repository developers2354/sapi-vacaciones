-- =============================================================================
-- 08 · TABLA public.portal_permisos
-- Usada por: sapi-vacaciones portal-permissions (GET/PUT/DELETE /portal/permissions)
-- Roles del portal de administración (Fase 2). Idempotente.
--
-- Quien NO aparece aquí (o tiene status = false) es colaborador normal: entra al
-- portal, pero no ve Reportes / Bajas / Lineamientos (subir) / Permisos.
--
-- Matriz de acceso (la calcula sapi-vacaciones a partir de rol + puede_ver_bajas):
--   ADMIN_PERSONAL                        → REPORTS_READ, GUIDELINES_WRITE, TERMINATION_GRANTS_WRITE,
--                                           FEATURE_FLAGS_WRITE
--   cualquier rol con puede_ver_bajas     → + TERMINATIONS_READ
-- =============================================================================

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
 RETURNS trigger
 LANGUAGE plpgsql
AS $function$
BEGIN
    NEW.updated_at = NOW();
    RETURN NEW;
END;
$function$;

DROP TRIGGER IF EXISTS trg_portal_permisos_updated_at ON public.portal_permisos;
CREATE TRIGGER trg_portal_permisos_updated_at BEFORE UPDATE ON public.portal_permisos FOR EACH ROW EXECUTE FUNCTION fn_update_portal_permisos_timestamp();

-- Índices
CREATE INDEX IF NOT EXISTS idx_portal_permisos_rol_status ON public.portal_permisos USING btree (rol, status);
CREATE INDEX IF NOT EXISTS idx_portal_permisos_person_id ON public.portal_permisos USING btree (person_id);

-- -----------------------------------------------------------------------------
-- Alta del PRIMER administrador (manual, una sola vez). Desde el portal, este
-- usuario da de alta a los demás (LIQUIDACIONES y también ADMIN_PERSONAL).
-- El trigger de 11_portal_permisos_ultimo_admin.sql impide quedarse sin admins.
-- Sustituir los valores y ejecutar:
--
-- INSERT INTO public.portal_permisos (num_empleado, person_id, nombre_persona, rol, puede_ver_bajas, otorgado_por)
-- VALUES ('<NUM_EMPLEADO>', '<PERSON_ID>', '<NOMBRE>', 'ADMIN_PERSONAL', true, 'ALTA_INICIAL')
-- ON CONFLICT (num_empleado) DO UPDATE
--    SET rol = EXCLUDED.rol, puede_ver_bajas = EXCLUDED.puede_ver_bajas, status = true;
-- -----------------------------------------------------------------------------
