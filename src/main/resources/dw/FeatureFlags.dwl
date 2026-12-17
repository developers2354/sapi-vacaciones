%dw 2.0

/**
 * Funcionalidades del portal (feature flags, Fase 3).
 * Fuente: tabla public.portal_feature_flags (sql/12_portal_feature_flags.sql).
 * Las claves solo se crean por SQL; la API solo las prende/apaga.
 */

var CLAVE_REGEX = /^[A-Z][A-Z0-9_]{1,49}$/

fun isValidClave(clave) = (clave default "") matches CLAVE_REGEX

/** Formato público de un registro de portal_feature_flags. */
fun toFlag(row) = {
    clave          : row.clave,
    habilitado     : (row.habilitado default false) as Boolean,
    descripcion    : row.descripcion,
    actualizadoPor : row.actualizado_por,
    updatedAt      : row.updated_at
}
