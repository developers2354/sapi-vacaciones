-- =============================================================================
-- team_kpis_snapshot: foto de los KPIs de la pantalla "Estructura" por gerente.
-- La llena cada hora el scheduler de sapi-oracle (scheduler-team-kpis.xml) desde el
-- reporte BIP sql/oracle-bip/team-kpis-snapshot.sql; la pantalla lee una fila por gerente.
-- =============================================================================
CREATE TABLE IF NOT EXISTS public.team_kpis_snapshot (
    manager_id     varchar(30) NOT NULL,
    total          integer     NOT NULL,
    en_vacaciones  integer     NOT NULL,
    proximas_7d    integer     NOT NULL,
    as_of          timestamptz NOT NULL,
    CONSTRAINT team_kpis_snapshot_pkey PRIMARY KEY (manager_id)
);

-- Limpieza de gerentes que ya no lo son (DELETE ... WHERE as_of < corrida actual)
CREATE INDEX IF NOT EXISTS idx_team_kpis_snapshot_as_of ON public.team_kpis_snapshot USING btree (as_of);
