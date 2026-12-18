-- Apply only after Phase 3 is installed. Existing RPCs are SECURITY DEFINER.
-- Review other clients first: this intentionally prevents direct ledger mutations.
BEGIN;
REVOKE INSERT, UPDATE, DELETE ON public.fee_invoices, public.fee_invoice_items,
 public.fee_payments, public.fee_payment_reversals FROM anon, authenticated, PUBLIC;
REVOKE UPDATE ON public.profiles FROM anon, authenticated, PUBLIC;
GRANT UPDATE (full_name) ON public.profiles TO authenticated;
-- New attendance writes must use a student from the same school.
DO $$ BEGIN
 IF NOT EXISTS (SELECT 1 FROM pg_constraint WHERE conname = 'attendance_student_school_fk' AND conrelid = 'public.attendance'::regclass) THEN
  ALTER TABLE public.attendance ADD CONSTRAINT attendance_student_school_fk FOREIGN KEY (student_id, school_id) REFERENCES public.students(id, school_id) NOT VALID;
 END IF;
END $$;
ALTER TABLE public.attendance VALIDATE CONSTRAINT attendance_student_school_fk;
COMMIT;
