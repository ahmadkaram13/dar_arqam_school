BEGIN;
-- Preserve legacy rows; enforce these checks on new or edited records.
ALTER TABLE public.staff_directory DROP CONSTRAINT IF EXISTS staff_name_quality;
ALTER TABLE public.staff_directory ADD CONSTRAINT staff_name_quality CHECK (
 char_length(btrim(full_name)) BETWEEN 2 AND 120
 AND full_name ~ '[A-Za-zÀ-ÖØ-öø-ÿĀ-žء-غف-يٹ-ے]'
 AND full_name !~ '[^A-Za-zÀ-ÖØ-öø-ÿĀ-žء-غف-يٹ-ےَ-ْ .’''-]'
) NOT VALID;
ALTER TABLE public.staff_directory DROP CONSTRAINT IF EXISTS staff_role_quality;
ALTER TABLE public.staff_directory ADD CONSTRAINT staff_role_quality CHECK (
 char_length(btrim(job_role)) BETWEEN 2 AND 120
 AND job_role ~ '[A-Za-zÀ-ÖØ-öø-ÿĀ-žء-غف-يٹ-ے]'
 AND job_role !~ '[[:cntrl:]]'
) NOT VALID;
ALTER TABLE public.staff_directory DROP CONSTRAINT IF EXISTS staff_mobile_format;
ALTER TABLE public.staff_directory ADD CONSTRAINT staff_mobile_format CHECK (contact ~ '^03[0-9]{9}$') NOT VALID;
-- Reject duplicate new contacts within a school, without deleting legacy data.
-- The unique index is deliberately transactional: if legacy duplicates exist,
-- the migration rolls back rather than choosing which record to remove.
CREATE UNIQUE INDEX IF NOT EXISTS staff_directory_school_contact_unique
 ON public.staff_directory(school_id, contact) WHERE contact ~ '^03[0-9]{9}$';
COMMIT;
