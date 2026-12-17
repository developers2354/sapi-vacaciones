
-- =============================================================================
-- 11 · PROTECCIÓN "ÚLTIMO ADMINISTRADOR" en public.portal_permisos
-- Usada por: sapi-vacaciones portal-permissions (PUT/DELETE /portal/permissions)
-- Idempotente. Requiere 08_portal_permisos.sql.
--
-- Desde el portal un ADMIN_PERSONAL puede dar de alta, degradar o quitar a otros
-- administradores (nunca a sí mismo). Este trigger impide que el portal se quede
-- sin ningún ADMIN_PERSONAL activo, incluso con dos cambios simultáneos
-- (A degrada a B mientras B degrada a A): el advisory lock serializa esas
-- operaciones y el conteo se hace con el snapshot más reciente.
--
-- Error: 'PORTAL_ULTIMO_ADMIN: ...' → sapi-vacaciones lo traduce a 409 (APP:CONFLICT).
-- =============================================================================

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
