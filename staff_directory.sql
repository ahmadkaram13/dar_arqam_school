BEGIN;
CREATE TABLE IF NOT EXISTS public.staff_directory (
 id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
 school_id uuid NOT NULL REFERENCES public.schools(id) ON DELETE RESTRICT,
 full_name text NOT NULL CHECK (length(trim(full_name)) > 0),
 job_role text NOT NULL CHECK (length(trim(job_role)) > 0),
 contact text NOT NULL DEFAULT '',
 status text NOT NULL DEFAULT 'active' CHECK (status IN ('active','pending','inactive')),
 created_at timestamptz NOT NULL DEFAULT now()
);
ALTER TABLE public.staff_directory ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON public.staff_directory FROM anon, authenticated;
GRANT SELECT, INSERT, UPDATE ON public.staff_directory TO authenticated;
DROP POLICY IF EXISTS staff_directory_admin ON public.staff_directory;
CREATE POLICY staff_directory_admin ON public.staff_directory FOR ALL TO authenticated
 USING (public.has_active_school_membership(school_id, ARRAY['owner','admin']::text[]))
 WITH CHECK (public.has_active_school_membership(school_id, ARRAY['owner','admin']::text[]));
CREATE INDEX IF NOT EXISTS staff_directory_school_idx ON public.staff_directory(school_id);
COMMIT;
