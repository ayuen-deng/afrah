-- 0005_phase5_finance_and_ceo.sql
-- Phase 5: Finance & CEO: Expenses, Petty Cash Ledger, Payroll, QuickBooks Sync Queue, and Executive KPIs

-- 1. Enums
CREATE TYPE public.expense_category AS ENUM (
  'screen_maintenance',
  'electricity',
  'internet',
  'office_supplies',
  'marketing',
  'legal_and_compliance',
  'transport',
  'miscellaneous'
);

CREATE TYPE public.expense_status AS ENUM (
  'pending_approval',
  'approved',
  'rejected',
  'paid'
);

CREATE TYPE public.petty_cash_transaction_type AS ENUM (
  'disbursement',
  'replenishment'
);

CREATE TYPE public.quickbooks_sync_status AS ENUM (
  'pending',
  'synced',
  'failed'
);

-- 2. Operating Expenses Table
CREATE TABLE public.expenses (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  category public.expense_category NOT NULL,
  description text NOT NULL,
  amount bigint NOT NULL, -- integer UGX
  vendor_name text NOT NULL,
  invoice_number text,
  receipt_url text,
  status public.expense_status NOT NULL DEFAULT 'pending_approval',
  submitted_by uuid NOT NULL REFERENCES public.profiles(id) ON DELETE RESTRICT,
  approved_by uuid REFERENCES public.profiles(id) ON DELETE SET NULL,
  approved_at timestamptz,
  paid_at timestamptz,
  notes text,
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now()
);

ALTER TABLE public.expenses ENABLE ROW LEVEL SECURITY;

-- 3. Petty Cash Ledger (Append-Only)
CREATE TABLE public.petty_cash_ledger (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  transaction_type public.petty_cash_transaction_type NOT NULL,
  amount bigint NOT NULL, -- integer UGX
  balance_after bigint NOT NULL, -- integer UGX
  reason text NOT NULL,
  recorded_by uuid NOT NULL REFERENCES public.profiles(id) ON DELETE RESTRICT,
  receipt_url text,
  created_at timestamptz NOT NULL DEFAULT now()
);

ALTER TABLE public.petty_cash_ledger ENABLE ROW LEVEL SECURITY;

-- 4. Payroll Runs Table
CREATE TABLE public.payroll_runs (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  period_month text NOT NULL, -- 'YYYY-MM'
  total_gross bigint NOT NULL, -- integer UGX
  total_paye bigint NOT NULL,  -- integer UGX
  total_nssf bigint NOT NULL,  -- integer UGX
  total_net bigint NOT NULL,   -- integer UGX
  status text NOT NULL DEFAULT 'draft',
  approved_by uuid REFERENCES public.profiles(id) ON DELETE SET NULL,
  approved_at timestamptz,
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now(),
  CONSTRAINT unique_payroll_period UNIQUE (period_month)
);

ALTER TABLE public.payroll_runs ENABLE ROW LEVEL SECURITY;

-- 5. Payroll Line Items
CREATE TABLE public.payroll_items (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  payroll_run_id uuid NOT NULL REFERENCES public.payroll_runs(id) ON DELETE CASCADE,
  employee_id uuid NOT NULL REFERENCES public.profiles(id) ON DELETE RESTRICT,
  basic_salary bigint NOT NULL,
  allowances bigint NOT NULL DEFAULT 0,
  bonuses bigint NOT NULL DEFAULT 0,
  gross_pay bigint NOT NULL,
  paye_tax bigint NOT NULL,
  nssf_employee bigint NOT NULL,
  nssf_employer bigint NOT NULL,
  other_deductions bigint NOT NULL DEFAULT 0,
  net_pay bigint NOT NULL,
  created_at timestamptz NOT NULL DEFAULT now()
);

ALTER TABLE public.payroll_items ENABLE ROW LEVEL SECURITY;

-- 6. QuickBooks Sync Queue & Audit
CREATE TABLE public.quickbooks_sync_queue (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  entity_type text NOT NULL, -- 'invoice', 'payment', 'expense'
  entity_id uuid NOT NULL,
  status public.quickbooks_sync_status NOT NULL DEFAULT 'pending',
  retry_count integer NOT NULL DEFAULT 0,
  qb_id text,
  last_error text,
  synced_at timestamptz,
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now()
);

ALTER TABLE public.quickbooks_sync_queue ENABLE ROW LEVEL SECURITY;

-- 7. Executive KPIs Table
CREATE TABLE public.executive_kpis (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  name text NOT NULL,
  target_value numeric(12, 2) NOT NULL,
  actual_value numeric(12, 2) NOT NULL,
  unit text NOT NULL DEFAULT 'UGX',
  period text NOT NULL, -- '2024-Q2', etc.
  status text NOT NULL DEFAULT 'on_track',
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now()
);

ALTER TABLE public.executive_kpis ENABLE ROW LEVEL SECURITY;

-- 8. Audit Triggers
CREATE TRIGGER trg_audit_expenses
AFTER INSERT OR UPDATE OR DELETE ON public.expenses
FOR EACH ROW EXECUTE FUNCTION public.audit_row();

CREATE TRIGGER trg_audit_payroll_runs
AFTER INSERT OR UPDATE OR DELETE ON public.payroll_runs
FOR EACH ROW EXECUTE FUNCTION public.audit_row();

CREATE TRIGGER trg_audit_executive_kpis
AFTER INSERT OR UPDATE OR DELETE ON public.executive_kpis
FOR EACH ROW EXECUTE FUNCTION public.audit_row();

-- 9. Security Definer RPCs

-- Approve Expense RPC
CREATE OR REPLACE FUNCTION public.approve_expense(
  p_expense_id uuid,
  p_status public.expense_status
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
  IF NOT public.has_role('finance', 'ceo', 'super_admin') THEN
    RAISE EXCEPTION 'Access denied: Executive or Finance privileges required.';
  END IF;

  UPDATE public.expenses
  SET status = p_status,
      approved_by = auth.uid(),
      approved_at = now(),
      updated_at = now()
  WHERE id = p_expense_id;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'Expense record not found.';
  END IF;

  RETURN jsonb_build_object(
    'expense_id', p_expense_id,
    'status', p_status
  );
END;
$$;

-- 10. Row Level Security Policies

-- Expenses:
CREATE POLICY "expenses_read"
ON public.expenses
FOR SELECT
TO authenticated
USING (public.has_role('finance', 'ceo', 'operations_manager', 'super_admin') OR submitted_by = auth.uid());

CREATE POLICY "expenses_submit"
ON public.expenses
FOR INSERT
TO authenticated
WITH CHECK (submitted_by = auth.uid());

CREATE POLICY "expenses_finance_update"
ON public.expenses
FOR UPDATE
TO authenticated
USING (public.has_role('finance', 'ceo', 'super_admin'));

-- Petty cash:
CREATE POLICY "petty_cash_access"
ON public.petty_cash_ledger
FOR ALL
TO authenticated
USING (public.has_role('finance', 'ceo', 'super_admin'));

-- Payroll:
CREATE POLICY "payroll_access"
ON public.payroll_runs
FOR ALL
TO authenticated
USING (public.has_role('finance', 'ceo', 'super_admin'));

CREATE POLICY "payroll_items_access"
ON public.payroll_items
FOR ALL
TO authenticated
USING (public.has_role('finance', 'ceo', 'super_admin') OR employee_id = auth.uid());

-- QuickBooks sync queue:
CREATE POLICY "quickbooks_sync_access"
ON public.quickbooks_sync_queue
FOR ALL
TO authenticated
USING (public.has_role('finance', 'super_admin'));

-- Executive KPIs:
CREATE POLICY "executive_kpis_access"
ON public.executive_kpis
FOR ALL
TO authenticated
USING (public.has_role('ceo', 'super_admin', 'finance'));

-- 11. Privileges
REVOKE ALL ON public.expenses FROM anon, authenticated;
REVOKE ALL ON public.petty_cash_ledger FROM anon, authenticated;
REVOKE ALL ON public.payroll_runs FROM anon, authenticated;
REVOKE ALL ON public.payroll_items FROM anon, authenticated;
REVOKE ALL ON public.quickbooks_sync_queue FROM anon, authenticated;
REVOKE ALL ON public.executive_kpis FROM anon, authenticated;

GRANT SELECT, INSERT ON public.expenses TO authenticated;
GRANT UPDATE ON public.expenses TO authenticated;
GRANT ALL ON public.petty_cash_ledger TO authenticated;
GRANT ALL ON public.payroll_runs TO authenticated;
GRANT ALL ON public.payroll_items TO authenticated;
GRANT ALL ON public.quickbooks_sync_queue TO authenticated;
GRANT ALL ON public.executive_kpis TO authenticated;

GRANT EXECUTE ON FUNCTION public.approve_expense TO authenticated;
