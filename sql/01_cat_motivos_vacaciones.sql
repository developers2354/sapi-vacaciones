-- =============================================================================
-- 01 · TABLA public.cat_motivos_vacaciones
-- Usada por: get-motivos-vacaciones, get-additional-days-history (join del nombre del motivo)
-- DDL regenerado desde la BD viva (fuente de verdad). Idempotente.
-- =============================================================================

CREATE TABLE IF NOT EXISTS public.cat_motivos_vacaciones (
    idu_motivo integer NOT NULL,
    nom_motivo varchar(100) NOT NULL,
    opc_activo boolean DEFAULT true,
    CONSTRAINT cat_motivos_vacaciones_pkey PRIMARY KEY (idu_motivo)
);

-- Catálogo de motivos (idempotente: actualiza nombre y estado si el motivo ya existe)
INSERT INTO public.cat_motivos_vacaciones (idu_motivo, nom_motivo, opc_activo) VALUES
    (0, 'Dias pendientes ano anterior', true),
    (1, 'Temporada', true),
    (2, 'Horas Extras', true),
    (3, 'Dias festivos', true),
    (4, 'otro', true)
ON CONFLICT (idu_motivo) DO UPDATE
    SET nom_motivo = EXCLUDED.nom_motivo,
        opc_activo = EXCLUDED.opc_activo;

