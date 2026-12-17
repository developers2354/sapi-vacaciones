%dw 2.0

/**
 * Matriz de acceso del portal de administración (Fase 2).
 * Fuente: tabla public.portal_permisos (sql/08_portal_permisos.sql).
 *   ADMIN_PERSONAL                    → REPORTS_READ, GUIDELINES_WRITE, TERMINATION_GRANTS_WRITE, FEATURE_FLAGS_WRITE
 *   cualquier rol con puede_ver_bajas → + TERMINATIONS_READ
 * Un registro inactivo (status = false) o inexistente no otorga nada.
 */

var ROLES = ["ADMIN_PERSONAL", "LIQUIDACIONES"]

fun permissionsOf(row) =
    if (row == null or !((row.status default false) as Boolean)) []
    else
        (if (row.rol == "ADMIN_PERSONAL") ["REPORTS_READ", "GUIDELINES_WRITE", "TERMINATION_GRANTS_WRITE", "FEATURE_FLAGS_WRITE"] else [])
        ++ (if ((row.puede_ver_bajas default false) as Boolean) ["TERMINATIONS_READ"] else [])

/** Formato público de un registro de portal_permisos. */
fun toPermission(row) = {
    numEmpleado   : row.num_empleado,
    personId      : row.person_id,
    nombrePersona : row.nombre_persona,
    rol           : row.rol,
    puedeVerBajas : (row.puede_ver_bajas default false) as Boolean,
    status        : (row.status default false) as Boolean,
    otorgadoPor   : row.otorgado_por,
    fechaAlta     : row.fecha_alta,
    updatedAt     : row.updated_at,
    permisos      : permissionsOf(row)
}

/** Acceso efectivo de un empleado: sin registro → rol null y permisos []. */
fun toAccess(numEmpleado, row) = {
    numEmpleado : numEmpleado,
    rol         : if (isEmpty(permissionsOf(row))) null else row.rol,
    permisos    : permissionsOf(row)
}
