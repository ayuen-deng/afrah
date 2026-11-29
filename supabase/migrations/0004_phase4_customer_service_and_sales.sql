-- 0004_phase4_customer_service_and_sales.sql
-- Phase 4: Customer Service & Sales: Queries, Visitors, Reminders, Leads, Pipeline, Quotes, and Commissions

-- 1. Enums
CREATE TYPE public.query_status AS ENUM (
  'open',
  'in_progress',
  'resolved',
  'closed'
);

CREATE TYPE public.reminder_status AS ENUM (
  'pending',
  'done',
  'snoozed'
);

CREATE TYPE public.lead_stage AS ENUM (
  'new_lead',
  'contacted',
  'discovery',
  'proposal_sent',
  'negotiation',
  'won',
  'lost'
);

CREATE TYPE public.quote_status AS ENUM (
  'draft',
  'sent',
  'accepted',
  'rejected',
  'converted'
);

-- 2. Customer Service Queries Table
CREATE TABLE public.queries (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  customer_id uuid REFERENCES public.profiles(id) ON DELETE SET NULL,
  contact_name text NOT NULL,
  contact_email text,
  contact_phone text,
  channel text NOT NULL DEFAULT 'phone',
  subject text NOT NULL,
  description text NOT NULL,
  status public.query_status NOT NULL DEFAULT 'open',
  assigned_to uuid REFERENCES public.profiles(id) ON DELETE SET NULL,
  resolution_notes text,
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now()
);

ALTER TABLE public.queries ENABLE ROW LEVEL SECURITY;

-- 3. Office Visitors Log Table
CREATE TABLE public.visitors (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  full_name text NOT NULL,
  company text,
  phone text NOT NULL,
  purpose text NOT NULL,
  host_employee_id uuid REFERENCES public.profiles(id) ON DELETE SET NULL,
  checked_in_at timestamptz NOT NULL DEFAULT now(),
  checked_out_at timestamptz,
  notes text,
  created_by uuid REFERENCES public.profiles(id) ON DELETE SET NULL
);

ALTER TABLE public.visitors ENABLE ROW LEVEL SECURITY;

-- 4. Staff Reminders Table
CREATE TABLE public.reminders (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id uuid NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
  title text NOT NULL,
  due_at timestamptz NOT NULL,
  priority text NOT NULL DEFAULT 'medium',
  status public.reminder_status NOT NULL DEFAULT 'pending',
  related_entity_type text,
  related_entity_id uuid,
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now()
);

ALTER TABLE public.reminders ENABLE ROW LEVEL SECURITY;

-- 5. Sales Leads / Pipeline Table
CREATE TABLE public.leads (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  assigned_to uuid REFERENCES public.profiles(id) ON DELETE SET NULL,
  contact_name text NOT NULL,
  company_name text NOT NULL,
  email text,
  phone text,
  stage public.lead_stage NOT NULL DEFAULT 'new_lead',
  deal_value bigint NOT NULL DEFAULT 0, -- integer UGX
  lost_reason text,
  notes text,
  converted_customer_id uuid REFERENCES public.profiles(id) ON DELETE SET NULL,
  converted_at timestamptz,
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now()
);

ALTER TABLE public.leads ENABLE ROW LEVEL SECURITY;

-- 6. Quotes Table (uses identical pricing engine rules)
CREATE TABLE public.quotes (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  quote_number text NOT NULL UNIQUE,
  lead_id uuid REFERENCES public.leads(id) ON DELETE SET NULL,
  customer_id uuid REFERENCES public.profiles(id) ON DELETE SET NULL,
  screen_id uuid REFERENCES public.screens(id) ON DELETE RESTRICT,
  created_by uuid NOT NULL REFERENCES public.profiles(id) ON DELETE RESTRICT,
  start_time timestamptz NOT NULL,
  end_time timestamptz NOT NULL,
  duration_hours numeric(6, 2) NOT NULL,
  base_price bigint NOT NULL,       -- integer UGX
  location_multiplier numeric(4, 2) NOT NULL DEFAULT 1.0,
  daypart_multiplier numeric(4, 2) NOT NULL DEFAULT 1.0,
  subtotal bigint NOT NULL,         -- integer UGX
  vat_amount bigint NOT NULL,       -- integer UGX
  total_amount bigint NOT NULL,     -- integer UGX
  status public.quote_status NOT NULL DEFAULT 'draft',
  valid_until date NOT NULL,
  notes text,
  converted_booking_id uuid REFERENCES public.bookings(id) ON DELETE SET NULL,
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now()
);

ALTER TABLE public.quotes ENABLE ROW LEVEL SECURITY;

-- 7. Sales Commissions Ledger Table
CREATE TABLE public.commissions (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  sales_rep_id uuid NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
  booking_id uuid NOT NULL REFERENCES public.bookings(id) ON DELETE CASCADE,
  rate_percentage numeric(5, 2) NOT NULL DEFAULT 10.00,
  commission_amount bigint NOT NULL, -- integer UGX
  is_paid boolean NOT NULL DEFAULT false,
  paid_at timestamptz,
  created_at timestamptz NOT NULL DEFAULT now()
);

ALTER TABLE public.commissions ENABLE ROW LEVEL SECURITY;

-- 8. Audit Triggers
CREATE TRIGGER trg_audit_queries
AFTER INSERT OR UPDATE OR DELETE ON public.queries
FOR EACH ROW EXECUTE FUNCTION public.audit_row();

CREATE TRIGGER trg_audit_visitors
AFTER INSERT OR UPDATE OR DELETE ON public.visitors
FOR EACH ROW EXECUTE FUNCTION public.audit_row();

CREATE TRIGGER trg_audit_reminders
AFTER INSERT OR UPDATE OR DELETE ON public.reminders
FOR EACH ROW EXECUTE FUNCTION public.audit_row();

CREATE TRIGGER trg_audit_leads
AFTER INSERT OR UPDATE OR DELETE ON public.leads
FOR EACH ROW EXECUTE FUNCTION public.audit_row();

CREATE TRIGGER trg_audit_quotes
AFTER INSERT OR UPDATE OR DELETE ON public.quotes
FOR EACH ROW EXECUTE FUNCTION public.audit_row();

CREATE TRIGGER trg_audit_commissions
AFTER INSERT OR UPDATE OR DELETE ON public.commissions
FOR EACH ROW EXECUTE FUNCTION public.audit_row();

-- 9. Security Definer RPCs

-- Convert Quote to Booking Hold RPC
CREATE OR REPLACE FUNCTION public.convert_quote_to_booking(
  p_quote_id uuid,
  p_target_customer_id uuid
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_quote public.quotes%ROWTYPE;
  v_hold_result jsonb;
  v_booking_id uuid;
BEGIN
  IF NOT public.has_role('sales_executive', 'customer_service_rep', 'super_admin') THEN
    RAISE EXCEPTION 'Access denied: Sales or Customer Service privileges required.';
  END IF;

  SELECT * INTO v_quote FROM public.quotes WHERE id = p_quote_id;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'Quote not found.';
  END IF;

  IF v_quote.status = 'converted' THEN
    RAISE EXCEPTION 'Quote has already been converted.';
  END IF;

  -- Create hold on target booking
  v_hold_result := public.create_booking_hold(
    v_quote.screen_id,
    v_quote.start_time,
    v_quote.end_time,
    v_quote.base_price,
    v_quote.location_multiplier,
    v_quote.daypart_multiplier,
    v_quote.subtotal,
    v_quote.vat_amount,
    v_quote.total_amount,
    'Converted from quote: ' || v_quote.quote_number
  );

  v_booking_id := (v_hold_result->>'booking_id')::uuid;

  -- Update Quote record
  UPDATE public.quotes
  SET status = 'converted',
      converted_booking_id = v_booking_id,
      updated_at = now()
  WHERE id = p_quote_id;

  RETURN jsonb_build_object(
    'quote_id', p_quote_id,
    'booking_id', v_booking_id,
    'ref', v_hold_result->>'ref',
    'expires_at', v_hold_result->>'expires_at'
  );
END;
$$;

-- 10. Row Level Security Policies

-- Queries:
CREATE POLICY "queries_access"
ON public.queries
FOR ALL
TO authenticated
USING (
  public.has_role('customer_service_rep', 'sales_executive', 'ceo', 'super_admin') OR
  customer_id = auth.uid()
);

-- Visitors:
CREATE POLICY "visitors_access"
ON public.visitors
FOR ALL
TO authenticated
USING (
  public.has_role('customer_service_rep', 'operations_manager', 'ceo', 'super_admin')
);

-- Reminders:
CREATE POLICY "reminders_owner_access"
ON public.reminders
FOR ALL
TO authenticated
USING (user_id = auth.uid())
WITH CHECK (user_id = auth.uid());

-- Leads:
CREATE POLICY "leads_access"
ON public.leads
FOR ALL
TO authenticated
USING (
  public.has_role('sales_executive', 'ceo', 'super_admin')
);

-- Quotes:
CREATE POLICY "quotes_access"
ON public.quotes
FOR ALL
TO authenticated
USING (
  public.has_role('sales_executive', 'customer_service_rep', 'ceo', 'super_admin') OR
  customer_id = auth.uid()
);

-- Commissions:
CREATE POLICY "commissions_access"
ON public.commissions
FOR ALL
TO authenticated
USING (
  sales_rep_id = auth.uid() OR
  public.has_role('finance', 'ceo', 'super_admin')
);

-- 11. Privileges
REVOKE ALL ON public.queries FROM anon, authenticated;
REVOKE ALL ON public.visitors FROM anon, authenticated;
REVOKE ALL ON public.reminders FROM anon, authenticated;
REVOKE ALL ON public.leads FROM anon, authenticated;
REVOKE ALL ON public.quotes FROM anon, authenticated;
REVOKE ALL ON public.commissions FROM anon, authenticated;

GRANT ALL ON public.queries TO authenticated;
GRANT ALL ON public.visitors TO authenticated;
GRANT ALL ON public.reminders TO authenticated;
GRANT ALL ON public.leads TO authenticated;
GRANT ALL ON public.quotes TO authenticated;
GRANT ALL ON public.commissions TO authenticated;

GRANT EXECUTE ON FUNCTION public.convert_quote_to_booking TO authenticated;
