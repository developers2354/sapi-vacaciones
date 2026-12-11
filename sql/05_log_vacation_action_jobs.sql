-- =============================================================================
-- 05 · TABLA public.log_vacation_action_jobs
-- Usada por: vacation-jobs (jobs async de aprobación/rechazo), notifications (authorizers)
-- DDL regenerado desde la BD viva (fuente de verdad). Idempotente.
-- =============================================================================

CREATE TABLE IF NOT EXISTS public.log_vacation_action_jobs (
    job_id varchar(120) NOT NULL,
    absence_id varchar(50) NOT NULL,
    person_id varchar(50) NOT NULL,
    action varchar(20) NOT NULL,
    status varchar(20) DEFAULT 'PROCESSING'::character varying NOT NULL,
    message text,
    error_detail text,
    created_at timestamp DEFAULT now() NOT NULL,
    updated_at timestamp DEFAULT now() NOT NULL,
    expires_at timestamp DEFAULT (now() + '24:00:00'::interval) NOT NULL,
    manager_person_id varchar(50) DEFAULT NULL::character varying,
    employee_person_id varchar(50) DEFAULT NULL::character varying,
    autorizo varchar(255),
    CONSTRAINT log_vacation_action_jobs_pkey PRIMARY KEY (job_id)
);

CREATE OR REPLACE FUNCTION public.fn_update_vacation_job_timestamp()
 RETURNS trigger
 LANGUAGE plpgsql
AS $function$
BEGIN
    NEW.updated_at = NOW();
    RETURN NEW;
END;
$function$;

DROP TRIGGER IF EXISTS trg_vacation_job_updated_at ON public.log_vacation_action_jobs;
CREATE TRIGGER trg_vacation_job_updated_at BEFORE UPDATE ON public.log_vacation_action_jobs FOR EACH ROW EXECUTE FUNCTION fn_update_vacation_job_timestamp();

-- Índices
CREATE INDEX IF NOT EXISTS idx_vac_jobs_absence_id ON public.log_vacation_action_jobs USING btree (absence_id);
CREATE INDEX IF NOT EXISTS idx_vac_jobs_employee_person_id ON public.log_vacation_action_jobs USING btree (employee_person_id);
CREATE INDEX IF NOT EXISTS idx_vac_jobs_expires_at ON public.log_vacation_action_jobs USING btree (expires_at);
CREATE INDEX IF NOT EXISTS idx_vac_jobs_manager_person_id ON public.log_vacation_action_jobs USING btree (manager_person_id);
CREATE INDEX IF NOT EXISTS idx_vac_jobs_person_id ON public.log_vacation_action_jobs USING btree (person_id);
CREATE INDEX IF NOT EXISTS idx_vac_jobs_status ON public.log_vacation_action_jobs USING btree (status);
