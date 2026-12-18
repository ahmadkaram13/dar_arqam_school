BEGIN;
CREATE TABLE IF NOT EXISTS public.fee_invoice_adjustments (
 id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
 school_id uuid NOT NULL,
 invoice_id uuid NOT NULL,
 category text NOT NULL CHECK (category IN ('Admission charge','Additional charge','Late fine','Discount','Correction increase','Correction decrease')),
 delta_pkr bigint NOT NULL CHECK (delta_pkr <> 0),
 previous_due_pkr bigint NOT NULL,
 new_due_pkr bigint NOT NULL,
 reason text NOT NULL CHECK (length(btrim(reason)) BETWEEN 1 AND 500),
 created_by uuid NOT NULL REFERENCES auth.users(id),
 created_at timestamptz NOT NULL DEFAULT now(),
 idempotency_key text NOT NULL,
 UNIQUE(school_id,idempotency_key),
 FOREIGN KEY(invoice_id,school_id) REFERENCES public.fee_invoices(id,school_id) ON DELETE RESTRICT
);
ALTER TABLE public.fee_invoice_adjustments ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS adjustment_read ON public.fee_invoice_adjustments;
CREATE POLICY adjustment_read ON public.fee_invoice_adjustments FOR SELECT TO authenticated USING (public.has_active_school_membership(school_id,ARRAY['owner','admin','accountant']::text[]));
REVOKE ALL ON public.fee_invoice_adjustments FROM PUBLIC,anon,authenticated;
GRANT SELECT ON public.fee_invoice_adjustments TO authenticated;
CREATE OR REPLACE FUNCTION public.adjust_fee_invoice(p_school_id uuid,p_invoice_id uuid,p_category text,p_amount bigint,p_reason text,p_expected_due bigint,p_idempotency_key text) RETURNS uuid
LANGUAGE plpgsql SECURITY DEFINER SET search_path TO '' AS $$
DECLARE inv public.fee_invoices%ROWTYPE; old public.fee_invoice_adjustments%ROWTYPE; delta bigint; total bigint; result uuid;
BEGIN
 IF auth.uid() IS NULL OR NOT public.has_active_school_membership(p_school_id,ARRAY['owner','admin']::text[]) THEN RAISE EXCEPTION 'Administrator access required'; END IF;
 IF p_category IS NULL OR p_category NOT IN ('Admission charge','Additional charge','Late fine','Discount','Correction increase','Correction decrease') OR p_amount IS NULL OR p_amount NOT BETWEEN 1 AND 100000000 OR length(btrim(coalesce(p_reason,''))) NOT BETWEEN 1 AND 500 OR length(btrim(coalesce(p_idempotency_key,''))) NOT BETWEEN 1 AND 200 THEN RAISE EXCEPTION 'Invalid adjustment details'; END IF;
 delta := CASE WHEN p_category IN ('Discount','Correction decrease') THEN -p_amount ELSE p_amount END;
 PERFORM pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended(p_school_id::text || ':adjustment:' || p_idempotency_key,0));
 SELECT * INTO old FROM public.fee_invoice_adjustments WHERE school_id=p_school_id AND idempotency_key=p_idempotency_key;
 IF FOUND THEN
  IF old.invoice_id IS DISTINCT FROM p_invoice_id OR old.delta_pkr IS DISTINCT FROM delta OR old.category IS DISTINCT FROM p_category OR old.reason IS DISTINCT FROM btrim(p_reason) THEN RAISE EXCEPTION 'Request key already used'; END IF;
  RETURN old.id;
 END IF;
 SELECT * INTO inv FROM public.fee_invoices WHERE id=p_invoice_id AND school_id=p_school_id FOR UPDATE;
 IF NOT FOUND THEN RAISE EXCEPTION 'Invoice not found'; END IF;
 IF inv.amount_due_pkr IS DISTINCT FROM p_expected_due THEN RAISE EXCEPTION 'Invoice changed; refresh and retry'; END IF;
 total := inv.amount_due_pkr + delta;
 IF total < inv.paid_pkr OR total < 0 THEN RAISE EXCEPTION 'Adjusted fee cannot be below payments already received. Reverse a payment first if appropriate.'; END IF;
 INSERT INTO public.fee_invoice_adjustments(school_id,invoice_id,category,delta_pkr,previous_due_pkr,new_due_pkr,reason,created_by,idempotency_key) VALUES(p_school_id,p_invoice_id,p_category,delta,inv.amount_due_pkr,total,btrim(p_reason),auth.uid(),p_idempotency_key) RETURNING id INTO result;
 UPDATE public.fee_invoices SET amount_due_pkr=total,version=version+1,updated_at=now() WHERE id=p_invoice_id AND school_id=p_school_id;
 RETURN result;
END; $$;
REVOKE ALL ON FUNCTION public.adjust_fee_invoice(uuid,uuid,text,bigint,text,bigint,text) FROM PUBLIC,anon,authenticated;
GRANT EXECUTE ON FUNCTION public.adjust_fee_invoice(uuid,uuid,text,bigint,text,bigint,text) TO authenticated;
COMMIT;
