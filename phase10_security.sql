BEGIN;
-- Prevent direct changes to the ledger; existing authorized RPCs remain usable.
REVOKE INSERT, UPDATE, DELETE, TRUNCATE ON public.fee_invoices, public.fee_invoice_items, public.fee_payments, public.fee_payment_reversals, public.fee_invoice_adjustments, public.student_fee_rates, public.expenses FROM PUBLIC, anon, authenticated;
REVOKE UPDATE ON public.profiles FROM PUBLIC, anon, authenticated;
REVOKE UPDATE (role, school_id, user_id, email) ON public.profiles FROM PUBLIC, anon, authenticated;
GRANT UPDATE (full_name) ON public.profiles TO authenticated;
REVOKE INSERT, UPDATE, DELETE, TRUNCATE ON public.school_memberships FROM PUBLIC, anon, authenticated;
-- New users receive an unprivileged profile, never an automatic school membership.
CREATE OR REPLACE FUNCTION public.create_registration_profile_v10() RETURNS trigger
LANGUAGE plpgsql SECURITY DEFINER SET search_path = '' AS $$
BEGIN
 IF NEW.email IS NOT NULL THEN
 INSERT INTO public.profiles(user_id,full_name,email,role)
 VALUES(NEW.id,coalesce(nullif(left(trim(NEW.raw_user_meta_data->>'full_name'),120),''),'New user'),NEW.email,'student')
 ON CONFLICT (user_id) DO NOTHING;
 END IF;
 RETURN NEW;
END; $$;
REVOKE ALL ON FUNCTION public.create_registration_profile_v10() FROM PUBLIC, anon, authenticated;
DROP TRIGGER IF EXISTS create_registration_profile_v10 ON auth.users;
CREATE TRIGGER create_registration_profile_v10 AFTER INSERT ON auth.users FOR EACH ROW EXECUTE FUNCTION public.create_registration_profile_v10();
COMMIT;
