# Consultas por proceso — Vacaciones

Referencia de **todas las queries** que ejecutan los flujos Mule, agrupadas por proceso.
Indica en qué **base de datos** corre cada una y qué **flujo** la usa.

> **Dos bases de datos:**
> - **PostgreSQL** (`personal`, vía `sapi-vacaciones` / `sapi-oracle` con `PostgreSQL_Config`) → tablas propias de la app (logs, jobs, outbox, catálogos, notificaciones).
> - **Oracle HCM** (vía `sapi-oracle`) → datos maestros de empleados/ausencias (tablas `PER_*`, `anc_per_abs_entries`). Solo lectura.

El DDL de cada tabla PostgreSQL está en su `create_*.sql`. Aquí se documentan las **consultas de operación**.

---

## 1. Aprobar / Rechazar vacaciones (asíncrono con jobs)
**BD:** PostgreSQL · **Tabla:** `log_vacation_action_jobs` · **App:** `sapi-vacaciones`
Patrón: el cliente recibe un `jobId` al instante; un proceso ejecuta Oracle y actualiza el job; el front hace polling.

**1.1 Crear job** (`sapi-post-vacation-job-flow`):
```sql
INSERT INTO log_vacation_action_jobs
    (job_id, absence_id, person_id, manager_person_id, action, status,
     message, employee_person_id, created_at, updated_at, expires_at)
VALUES
    (:jobId, :absenceId, :personId, :managerPersonId, :action, 'PROCESSING',
     :message, :employeePersonId, NOW(), NOW(), NOW() + INTERVAL '24 hours');
```

**1.2 Actualizar resultado** (`sapi-patch-vacation-job-flow`):
```sql
UPDATE log_vacation_action_jobs
SET status = :status,            -- SUCCESS | FAILED
    message = :message,
    error_detail = :errorDetail
WHERE job_id = :jobId;
-- updated_at se actualiza solo (trigger trg_vacation_job_updated_at)
```

**1.3 Consultar estado / polling** (`sapi-get-vacation-job-flow`):
```sql
SELECT job_id, absence_id, person_id, action, status, message, error_detail,
       created_at, updated_at, expires_at
FROM log_vacation_action_jobs
WHERE job_id = :jobId;
```

**1.4 Limpieza de expirados** (`sapi-cleanup-vacation-jobs-scheduler-flow`, cada hora):
```sql
DELETE FROM log_vacation_action_jobs WHERE expires_at < NOW();
```

---

## 2. Notificaciones al empleado
**BD:** PostgreSQL · **Tabla:** `notifications_pendientes` · **App:** `sapi-vacaciones`
Generadas por el proceso async de vacaciones; el front las lee al abrir/refrescar. TTL 7 días.

**2.1 Crear notificación** (`sapi-post-notification-flow`):
```sql
INSERT INTO notifications_pendientes
    (person_id, tipo, titulo, mensaje, absence_id, job_id, leida, created_at, expires_at)
VALUES
    (:personId, :tipo, :titulo, :mensaje, :absenceId, :jobId, FALSE, NOW(), NOW() + INTERVAL '7 days');
-- tipo: VACACION_APROBADA | VACACION_RECHAZADA | ACCION_FALLIDA
```

**2.2 Listar notificaciones de una persona** (`sapi-get-notifications-flow`):
```sql
SELECT id, person_id, tipo, titulo, mensaje, absence_id, job_id, leida, created_at
FROM notifications_pendientes
WHERE person_id = :personId
  AND expires_at > NOW()
ORDER BY created_at DESC
LIMIT 50;
```

**2.3 Marcar como leídas** (`sapi-patch-notifications-read-flow`):
```sql
UPDATE notifications_pendientes
SET leida = TRUE
WHERE person_id = :personId
  AND expires_at > NOW();
```

**2.4 Limpieza de expiradas** (`sapi-cleanup-notifications-scheduler-flow`, cada hora):
```sql
DELETE FROM notifications_pendientes WHERE expires_at < NOW();
```

---

## 3. Días adicionales — log de auditoría
**BD:** PostgreSQL · **Tabla:** `log_dias_adicionales` · **App:** `sapi-vacaciones`

**3.1 Registrar log (idempotente)** (`sapi-post-additional-days-log-flow`):
```sql
INSERT INTO log_dias_adicionales
    (num_empleado, num_gerente, num_adicionales, idu_motivo, des_motivo, des_otromotivo, correlation_id)
VALUES
    (:numEmpleado, :numGerente, :numAdicionales, :iduMotivo, :desMotivo, :desOtromotivo, :correlationId)
ON CONFLICT (correlation_id) DO NOTHING;   -- reintentos no duplican
```

**3.2 Historial por empleado/año** (summary de días adicionales):
```sql
SELECT anio,
       SUM(num_adicionales) AS total_adicionales,
       COUNT(*)             AS num_asignaciones,
       MAX(fecha)           AS ultima_asignacion,
       num_gerente
FROM log_dias_adicionales
WHERE num_empleado = :personId
  AND (:anio IS NULL OR anio = :anio)
GROUP BY anio, num_gerente
ORDER BY anio DESC, ultima_asignacion DESC;
```

---

## 4. Días adicionales — reintento durable (Outbox)
**BD:** PostgreSQL · **Tabla:** `log_dias_adicionales_outbox` · **App:** `sapi-vacaciones`
Si falla el log directo, se persiste aquí (PENDING) y un scheduler reintenta con backoff.

**4.1 Encolar (idempotente)** (`sapi-post-additional-days-outbox-flow`):
```sql
INSERT INTO log_dias_adicionales_outbox
    (correlation_id, num_empleado, num_gerente, num_adicionales,
     idu_motivo, des_otromotivo, plan_name, assignment_id,
     status, intentos, max_intentos, proximo_intento)
VALUES
    (:correlationId, :numEmpleado, :numGerente, :numAdicionales,
     :iduMotivo, :desOtromotivo, :planName, :assignmentId,
     'PENDING', 0, 3, NOW())
ON CONFLICT (correlation_id) DO NOTHING;
```

**4.2 Tomar lote PENDING vencido** (`sapi-outbox-processor-scheduler-flow`, cada 60s):
```sql
SELECT id, correlation_id, num_empleado, num_gerente, num_adicionales,
       idu_motivo, des_otromotivo, intentos, max_intentos
FROM log_dias_adicionales_outbox
WHERE status = 'PENDING' AND proximo_intento <= NOW()
ORDER BY proximo_intento
LIMIT 50
FOR UPDATE SKIP LOCKED;   -- seguro entre réplicas
```

**4.3 Éxito → PROCESSED:**
```sql
UPDATE log_dias_adicionales_outbox
SET status = 'PROCESSED', fecha_proceso = NOW(), error_msg = NULL
WHERE id = :id;
```

**4.4 Falla → backoff / FAILED:**
```sql
UPDATE log_dias_adicionales_outbox
SET intentos        = intentos + 1,
    proximo_intento = fn_calcular_proximo_intento(intentos),   -- 30s, 2min, 10min...
    status          = CASE WHEN intentos + 1 >= max_intentos THEN 'FAILED' ELSE 'PENDING' END,
    error_msg       = :err
WHERE id = :id;
```

---

## 5. Catálogo: motivos de días adicionales
**BD:** PostgreSQL · **Tabla:** `cat_motivos_vacaciones` · **App:** `sapi-vacaciones`

**5.1 Listar motivos activos** (`sapi-get-motivos-vacaciones-flow`):
```sql
SELECT idu_motivo, nom_motivo
FROM cat_motivos_vacaciones
WHERE opc_activo = TRUE
ORDER BY idu_motivo;
```
Valores: `0` Días pendientes, `1` Temporada, `2` Horas Extras, `3` Días Festivos, `4` Otro.

---

## 6. Catálogo: colores por estatus — ❌ ELIMINADO (2026-06-19)
**Tabla:** `cat_estatus_colores` — **YA NO EXISTE en la BD.**

> Era un prototipo sin uso: los colores salen hardcodeados de `dw/StatusColors.dwl`
> (función `lookupColor`); ningún flujo consultaba la tabla. Se respaldó y se eliminó:
> respaldo en **`sql/_archivo/cat_estatus_colores.bak.sql`** (DDL + 3 filas, por si se necesita recrear).
>
> Comentarios stale por limpiar (opcional, en código): los `dw/StatusColors.dwl` de xapi/bapi aún
> mencionan la tabla, y existe un parámetro `colorsFromPg` vestigial que `lookupColor` ignora.

---

## 7. Suplentes
**BD:** PostgreSQL · **Tabla:** `usuarios_suplentes` · **App:** `sapi-vacaciones`
(Tabla preexistente; flujos `get-all-substitutes`, `get-substitute-by-id`, `post-substitute`,
`patch-substitute`, `delete-substitute`, `get-substitutes-by-manager`.)
Operaciones: SELECT paginado, SELECT por id, SELECT por gerente, INSERT, UPDATE (fecha_fin/status), DELETE lógico.

---

## 8. Listado de empleados del equipo (Oracle HCM)
**BD:** Oracle HCM · **App:** `sapi-oracle` · **Archivo:** `query_empleados_con_filtro_mes_anio.sql`
Query maestra (no PostgreSQL) que arma la lista de colaboradores de un gerente o departamento,
con colores de pendiente/empalme, filtro por mes/año y búsqueda por nombre/número, paginada.

**Parámetros:** `:p_manager_id`, `:p_department_id`, `:p_mes`, `:p_anio`, `:p_query`, `:p_offset`, `:p_limit`.
**Tablas Oracle:** `PER_ASSIGNMENT_SUPERVISORS_F`, `PER_ALL_ASSIGNMENTS_M`, `per_person_names_f`,
`PER_PERIODS_OF_SERVICE`, `anc_per_abs_entries`.
El SQL completo (2 ramas UNION ALL: por manager y por departamento) está en
`query_empleados_con_filtro_mes_anio.sql`.

---

## 9. Portal · Funcionalidades (feature flags)
**BD:** PostgreSQL · **Tablas:** `portal_feature_flags`, `portal_feature_flags_historial` · **App:** `sapi-vacaciones`
(Script `12_portal_feature_flags.sql`; flujos `sapi-get-feature-flags-flow`, `sapi-get-feature-flag-flow`, `sapi-put-feature-flag-flow`.)
```sql
-- Listado (bapi lo cachea 1 min para /employee y para el bloqueo de RF22)
SELECT clave, habilitado, descripcion, actualizado_por, updated_at FROM public.portal_feature_flags ORDER BY clave;
-- Uno
SELECT clave, habilitado, descripcion, actualizado_por, updated_at FROM public.portal_feature_flags WHERE clave = :clave;
-- Prender / apagar (solo claves existentes; el trigger escribe el historial)
UPDATE public.portal_feature_flags SET habilitado = :habilitado, actualizado_por = :actualizadoPor WHERE clave = :clave;
```
Claves: `DIAS_ADICIONALES` (RF22). Fila inexistente = apagada (bapi falla cerrado).

---

## 10. Permisos · protección del último administrador
**BD:** PostgreSQL · **Tabla:** `portal_permisos` · **Script:** `11_portal_permisos_ultimo_admin.sql`
Trigger `trg_portal_permisos_ultimo_admin` (BEFORE UPDATE OR DELETE): si la operación deja 0
`ADMIN_PERSONAL` activos lanza `PORTAL_ULTIMO_ADMIN`, que sapi-vacaciones devuelve como **409**.
Usa `pg_advisory_xact_lock` para serializar degradaciones simultáneas.

---

### Notas
- Las tablas con `correlation_id UNIQUE` usan `ON CONFLICT DO NOTHING` para **idempotencia** (reintentos seguros).
- Los `DELETE ... WHERE expires_at < NOW()` los disparan **schedulers** de Mule (no triggers de BD), cada hora.
- El `UPDATE` de `log_vacation_action_jobs` no toca `updated_at`: lo pone el **trigger** `trg_vacation_job_updated_at`.
- El backoff del outbox lo calcula la función `fn_calcular_proximo_intento(intentos)`.
