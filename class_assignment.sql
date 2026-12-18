BEGIN;
GRANT SELECT, INSERT ON public.classes TO authenticated;
-- Existing class RLS restricts creation to administrators and owners.
CREATE OR REPLACE FUNCTION public.assign_student_class_from_grade() RETURNS trigger
LANGUAGE plpgsql SECURITY INVOKER SET search_path = '' AS $$
DECLARE v_ids uuid[];
BEGIN
 IF TG_OP = 'UPDATE' THEN
   IF NEW.grade IS NOT DISTINCT FROM OLD.grade AND NEW.school_id IS NOT DISTINCT FROM OLD.school_id THEN RETURN NEW; END IF;
 END IF;
 SELECT array_agg(c.id) INTO v_ids FROM public.classes c
 WHERE c.school_id = NEW.school_id
 AND lower(trim(c.grade_name || ' - Section ' || c.section_name)) = lower(trim(NEW.grade));
 IF cardinality(v_ids) = 1 THEN NEW.class_id := v_ids[1];
 ELSIF TG_OP = 'UPDATE' THEN NEW.class_id := NULL;
 END IF;
 RETURN NEW;
END; $$;
DROP TRIGGER IF EXISTS assign_student_class_from_grade ON public.students;
CREATE TRIGGER assign_student_class_from_grade BEFORE INSERT OR UPDATE OF grade,school_id ON public.students FOR EACH ROW EXECUTE FUNCTION public.assign_student_class_from_grade();
-- Backfill only unambiguous compact labels (e.g. 1B), preserving existing links.
WITH matches AS (
 SELECT s.id, array_agg(c.id) ids FROM public.students s JOIN public.classes c ON c.school_id=s.school_id
 AND regexp_replace(replace(replace(lower(s.grade),'grade',''),'section',''),'[^a-z0-9]','','g') = regexp_replace(replace(lower(c.grade_name),'grade','') || lower(c.section_name),'[^a-z0-9]','','g')
 WHERE s.class_id IS NULL AND s.deleted_at IS NULL GROUP BY s.id HAVING count(*)=1
)
UPDATE public.students s SET class_id=m.ids[1],version=s.version+1,updated_at=now() FROM matches m WHERE s.id=m.id;
COMMIT;
