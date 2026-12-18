-- Apply after Phase 3. Existing invoices and class fee structures remain unchanged.
BEGIN;
CREATE TABLE IF NOT EXISTS public.student_fee_rates (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  school_id uuid NOT NULL,
  student_id uuid NOT NULL,
  effective_month date NOT NULL CHECK (extract(day from effective_month)=1),
  monthly_fee_pkr bigint NOT NULL CHECK (monthly_fee_pkr BETWEEN 0 AND 100000000),
  changed_by uuid NOT NULL REFERENCES auth.users(id),
  created_at timestamptz NOT NULL DEFAULT now(),
  FOREIGN KEY (student_id,school_id) REFERENCES public.students(id,school_id) ON DELETE RESTRICT
);
CREATE INDEX IF NOT EXISTS student_fee_rates_lookup ON public.student_fee_rates(school_id,student_id,effective_month DESC,created_at DESC,id DESC);
ALTER TABLE public.student_fee_rates ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON public.student_fee_rates FROM PUBLIC,anon,authenticated;
GRANT SELECT ON public.student_fee_rates TO authenticated;
DROP POLICY IF EXISTS student_fee_rates_read ON public.student_fee_rates;
CREATE POLICY student_fee_rates_read ON public.student_fee_rates FOR SELECT TO authenticated USING (public.has_active_school_membership(school_id,ARRAY['owner','admin','accountant']));

CREATE OR REPLACE FUNCTION public.set_student_monthly_fee(p_school_id uuid,p_admission_no text,p_amount bigint,p_effective_month date) RETURNS uuid
LANGUAGE plpgsql SECURITY DEFINER SET search_path TO '' AS $$
DECLARE v_student uuid; v_id uuid;
BEGIN
 IF NOT public.has_active_school_membership(p_school_id,ARRAY['owner','admin']) THEN RAISE EXCEPTION 'Only school administrators can change student fees'; END IF;
 IF p_amount IS NULL OR p_amount NOT BETWEEN 0 AND 100000000 OR p_effective_month IS NULL OR extract(day from p_effective_month)<>1 OR p_effective_month < date_trunc('month',now() AT TIME ZONE 'Asia/Karachi')::date THEN RAISE EXCEPTION 'Invalid amount or effective month'; END IF;
 SELECT id INTO v_student FROM public.students WHERE school_id=p_school_id AND admission_no=p_admission_no AND deleted_at IS NULL FOR UPDATE;
 IF NOT FOUND THEN RAISE EXCEPTION 'Student not found in school database'; END IF;
 INSERT INTO public.student_fee_rates(school_id,student_id,effective_month,monthly_fee_pkr,changed_by) VALUES(p_school_id,v_student,p_effective_month,p_amount,auth.uid()) RETURNING id INTO v_id;
 RETURN v_id;
END $$;

CREATE OR REPLACE FUNCTION public.admit_student_with_fee(p_school_id uuid,p_admission_no text,p_name text,p_grade text,p_amount bigint,p_effective_month date) RETURNS uuid
LANGUAGE plpgsql SECURITY DEFINER SET search_path TO '' AS $$
DECLARE v_student uuid;
BEGIN
 IF NOT public.has_active_school_membership(p_school_id,ARRAY['owner','admin']) THEN RAISE EXCEPTION 'Only school administrators can admit students with a fee'; END IF;
 IF coalesce(btrim(p_admission_no),'')='' OR coalesce(btrim(p_name),'')='' OR coalesce(btrim(p_grade),'')='' THEN RAISE EXCEPTION 'Student details required'; END IF;
 INSERT INTO public.students(school_id,admission_no,full_name,grade) VALUES(p_school_id,p_admission_no,p_name,p_grade) RETURNING id INTO v_student;
 PERFORM public.set_student_monthly_fee(p_school_id,p_admission_no,p_amount,p_effective_month);
 RETURN v_student;
END $$;

CREATE OR REPLACE FUNCTION public.create_student_monthly_invoice(p_school_id uuid,p_student_id uuid,p_billing_month date,p_idempotency_key text) RETURNS uuid
LANGUAGE plpgsql SECURITY DEFINER SET search_path TO '' AS $$
DECLARE v_rate bigint; v_id uuid;
BEGIN
 IF NOT public.has_active_school_membership(p_school_id,ARRAY['owner','admin','accountant']) THEN RAISE EXCEPTION 'Not authorized to generate invoices'; END IF;
 IF p_billing_month IS NULL OR extract(day from p_billing_month)<>1 OR coalesce(btrim(p_idempotency_key),'')='' THEN RAISE EXCEPTION 'Invalid invoice request'; END IF;
 -- Acquire locks in the same order as the existing invoice function.
 PERFORM pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended(p_school_id::text || ':invoice-key:' || btrim(p_idempotency_key),0));
 PERFORM pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended(p_school_id::text || ':student-month:' || p_student_id::text || ':' || p_billing_month::text,0));
 SELECT id INTO v_id FROM public.fee_invoices WHERE school_id=p_school_id AND student_id=p_student_id AND billing_month=p_billing_month;
 IF FOUND THEN RETURN v_id; END IF;
 PERFORM 1 FROM public.students WHERE id=p_student_id AND school_id=p_school_id AND deleted_at IS NULL FOR SHARE;
 IF NOT FOUND THEN RAISE EXCEPTION 'Student not found'; END IF;
 SELECT monthly_fee_pkr INTO v_rate FROM public.student_fee_rates WHERE school_id=p_school_id AND student_id=p_student_id AND effective_month<=p_billing_month ORDER BY effective_month DESC,created_at DESC,id DESC LIMIT 1;
 IF NOT FOUND THEN
   RETURN public.create_fee_invoice(p_school_id,p_student_id,p_billing_month,ARRAY[]::uuid[],p_idempotency_key);
 END IF;
 INSERT INTO public.fee_invoices(school_id,student_id,billing_month,amount_due_pkr,idempotency_key) VALUES(p_school_id,p_student_id,p_billing_month,v_rate,p_idempotency_key) RETURNING id INTO v_id;
 INSERT INTO public.fee_invoice_items(school_id,invoice_id,item_name,amount_pkr) VALUES(p_school_id,v_id,'Individual monthly tuition',v_rate);
 RETURN v_id;
END $$;
REVOKE ALL ON FUNCTION public.set_student_monthly_fee(uuid,text,bigint,date),public.admit_student_with_fee(uuid,text,text,text,bigint,date),public.create_student_monthly_invoice(uuid,uuid,date,text) FROM PUBLIC,anon,authenticated;
GRANT EXECUTE ON FUNCTION public.set_student_monthly_fee(uuid,text,bigint,date),public.admit_student_with_fee(uuid,text,text,text,bigint,date),public.create_student_monthly_invoice(uuid,uuid,date,text) TO authenticated;
COMMIT;
