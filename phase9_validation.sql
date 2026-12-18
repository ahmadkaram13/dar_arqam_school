BEGIN;
ALTER TABLE public.students ADD COLUMN IF NOT EXISTS guardian_mobile text, ADD COLUMN IF NOT EXISTS emergency_mobile text;
ALTER TABLE public.students DROP CONSTRAINT IF EXISTS student_guardian_mobile_format;
ALTER TABLE public.students ADD CONSTRAINT student_guardian_mobile_format CHECK (guardian_mobile IS NULL OR guardian_mobile ~ '^03[0-9]{9}$') NOT VALID;
ALTER TABLE public.students DROP CONSTRAINT IF EXISTS student_emergency_mobile_format;
ALTER TABLE public.students ADD CONSTRAINT student_emergency_mobile_format CHECK (emergency_mobile IS NULL OR emergency_mobile ~ '^03[0-9]{9}$') NOT VALID;
ALTER TABLE public.staff_directory DROP CONSTRAINT IF EXISTS staff_mobile_format;
ALTER TABLE public.staff_directory ADD CONSTRAINT staff_mobile_format CHECK (contact ~ '^03[0-9]{9}$') NOT VALID;
CREATE OR REPLACE FUNCTION public.save_student_contacts(p_school_id uuid,p_admission text,p_mobile text,p_emergency text) RETURNS void LANGUAGE plpgsql SECURITY DEFINER SET search_path TO '' AS $$
BEGIN
 IF NOT public.has_active_school_membership(p_school_id,ARRAY['owner','admin','teacher']) THEN RAISE EXCEPTION 'Not authorized'; END IF;
 IF p_mobile IS NULL OR p_mobile !~ '^03[0-9]{9}$' OR (coalesce(p_emergency,'')<>'' AND p_emergency !~ '^03[0-9]{9}$') THEN RAISE EXCEPTION 'Invalid mobile number'; END IF;
 UPDATE public.students SET guardian_mobile=p_mobile,emergency_mobile=nullif(p_emergency,''),updated_at=now(),version=version+1 WHERE school_id=p_school_id AND admission_no=p_admission AND deleted_at IS NULL;
 IF NOT FOUND THEN RAISE EXCEPTION 'Student not found'; END IF;
END $$;
CREATE OR REPLACE FUNCTION public.admit_student_with_contacts(p_school_id uuid,p_admission_no text,p_name text,p_grade text,p_amount bigint,p_effective_month date,p_mobile text,p_emergency text) RETURNS uuid LANGUAGE plpgsql SECURITY DEFINER SET search_path TO '' AS $$
DECLARE v_id uuid;
BEGIN
 IF NOT public.has_active_school_membership(p_school_id,ARRAY['owner','admin','teacher']) THEN RAISE EXCEPTION 'Not authorized'; END IF;
 IF coalesce(length(trim(p_name)),0) NOT BETWEEN 1 AND 120 OR coalesce(p_admission_no,'') !~ '^[A-Za-z0-9-]{1,40}$' OR coalesce(trim(p_grade),'')='' THEN RAISE EXCEPTION 'Invalid student details'; END IF;
 IF p_amount IS NOT NULL THEN
 v_id:=public.admit_student_with_fee(p_school_id,p_admission_no,p_name,p_grade,p_amount,p_effective_month);
 ELSE
 IF public.has_active_school_membership(p_school_id,ARRAY['owner','admin']) THEN RAISE EXCEPTION 'Monthly fee required'; END IF;
 INSERT INTO public.students(school_id,admission_no,full_name,grade) VALUES(p_school_id,p_admission_no,p_name,p_grade) RETURNING id INTO v_id;
 END IF;
 PERFORM public.save_student_contacts(p_school_id,p_admission_no,p_mobile,p_emergency);
 RETURN v_id;
END $$;
REVOKE ALL ON FUNCTION public.save_student_contacts(uuid,text,text,text),public.admit_student_with_contacts(uuid,text,text,text,bigint,date,text,text) FROM PUBLIC,anon,authenticated;
GRANT EXECUTE ON FUNCTION public.save_student_contacts(uuid,text,text,text),public.admit_student_with_contacts(uuid,text,text,text,bigint,date,text,text) TO authenticated;
COMMIT;
