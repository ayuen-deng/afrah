-- 0002_phase2_booking_slice.sql
-- Phase 2: Booking Vertical Slice: Screens, Bookings, Exclusion Constraints, Invoicing, Payments, Webhook Events

CREATE EXTENSION IF NOT EXISTS btree_gist;

-- 1. Status Enums
CREATE TYPE public.screen_status AS ENUM (
  'available',
  'maintenance',
  'offline'
);

CREATE TYPE public.booking_payment_status AS ENUM (
  'pending_payment',
  'held',
  'paid',
  'failed',
  'refunded'
);

CREATE TYPE public.campaign_lifecycle_status AS ENUM (
  'pending_upload',
  'pending_review',
  'approved',
  'rejected',
  'live',
  'completed'
);

CREATE TYPE public.invoice_status AS ENUM (
  'draft',
  'issued',
  'paid',
  'voided'
);

CREATE TYPE public.payment_method_type AS ENUM (
  'mtn_momo',
  'airtel_money',
  'pesapal',
  'bank_transfer',
  'cash'
);

-- 2. Screens Table
CREATE TABLE public.screens (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  name text NOT NULL,
  location text NOT NULL,
  city text NOT NULL DEFAULT 'Kampala',
  lat numeric(10, 7) NOT NULL,
  lng numeric(10, 7) NOT NULL,
  size text NOT NULL DEFAULT '10ft × 8ft',
  resolution text NOT NULL DEFAULT '1920×1080',
  price_per_hour bigint NOT NULL DEFAULT 50000, -- Integer UGX
  location_type text NOT NULL DEFAULT 'cbd',
  status public.screen_status NOT NULL DEFAULT 'available',
  uptime_pct numeric(5, 2) NOT NULL DEFAULT 100.00,
  image_url text,
  is_active boolean NOT NULL DEFAULT true,
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now()
);

ALTER TABLE public.screens ENABLE ROW LEVEL SECURITY;

-- 3. Bookings Table with PostgreSQL Range & Exclusion Constraint
CREATE TABLE public.bookings (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  ref text NOT NULL UNIQUE,
  customer_id uuid NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
  screen_id uuid NOT NULL REFERENCES public.screens(id) ON DELETE RESTRICT,
  start_time timestamptz NOT NULL,
  end_time timestamptz NOT NULL,
  slot_range tstzrange NOT NULL GENERATED ALWAYS AS (tstzrange(start_time, end_time, '[)')) STORED,
  duration_hours numeric(6, 2) NOT NULL,
  base_price bigint NOT NULL,       -- integer UGX
  location_multiplier numeric(4, 2) NOT NULL DEFAULT 1.0,
  daypart_multiplier numeric(4, 2) NOT NULL DEFAULT 1.0,
  subtotal bigint NOT NULL,         -- integer UGX
  vat_rate numeric(4, 2) NOT NULL DEFAULT 0.18,
  vat_amount bigint NOT NULL,       -- integer UGX
  total_amount bigint NOT NULL,     -- integer UGX
  payment_status public.booking_payment_status NOT NULL DEFAULT 'held',
  campaign_status public.campaign_lifecycle_status NOT NULL DEFAULT 'pending_upload',
  hold_expires_at timestamptz,
  special_instructions text,
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now(),
  CONSTRAINT check_booking_time_valid CHECK (end_time > start_time),
  -- Double booking exclusion constraint: No overlapping active holds or paid bookings on the same screen
  CONSTRAINT exclude_double_booking EXCLUDE USING gist (
    screen_id WITH =,
    slot_range WITH &&
  ) WHERE (payment_status IN ('held', 'paid'))
);

ALTER TABLE public.bookings ENABLE ROW LEVEL SECURITY;

-- 4. Invoices Table
CREATE TABLE public.invoices (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  number text NOT NULL UNIQUE,
  booking_id uuid REFERENCES public.bookings(id) ON DELETE SET NULL,
  customer_id uuid NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
  subtotal bigint NOT NULL,     -- integer UGX
  vat_amount bigint NOT NULL,   -- integer UGX
  total_amount bigint NOT NULL, -- integer UGX
  status public.invoice_status NOT NULL DEFAULT 'draft',
  due_date date NOT NULL,
  paid_at timestamptz,
  notes text,
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now()
);

ALTER TABLE public.invoices ENABLE ROW LEVEL SECURITY;

-- 5. Payments Table
CREATE TABLE public.payments (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  booking_id uuid REFERENCES public.bookings(id) ON DELETE RESTRICT,
  invoice_id uuid REFERENCES public.invoices(id) ON DELETE RESTRICT,
  customer_id uuid NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
  amount bigint NOT NULL, -- integer UGX
  method public.payment_method_type NOT NULL,
  status text NOT NULL DEFAULT 'pending',
  pesapal_order_tracking_id text UNIQUE,
  pesapal_merchant_reference text UNIQUE,
  failure_reason text,
  completed_at timestamptz,
  created_at timestamptz NOT NULL DEFAULT now()
);

ALTER TABLE public.payments ENABLE ROW LEVEL SECURITY;

-- 6. Webhook Events Table (Idempotency Guard)
CREATE TABLE public.webhook_events (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  provider text NOT NULL,
  idempotency_key text NOT NULL UNIQUE,
  event_type text NOT NULL,
  payload jsonb NOT NULL,
  processed_at timestamptz NOT NULL DEFAULT now()
);

ALTER TABLE public.webhook_events ENABLE ROW LEVEL SECURITY;

-- 7. Audit Triggers on Phase 2 Tables
CREATE TRIGGER trg_audit_screens
AFTER INSERT OR UPDATE OR DELETE ON public.screens
FOR EACH ROW EXECUTE FUNCTION public.audit_row();

CREATE TRIGGER trg_audit_bookings
AFTER INSERT OR UPDATE OR DELETE ON public.bookings
FOR EACH ROW EXECUTE FUNCTION public.audit_row();

CREATE TRIGGER trg_audit_invoices
AFTER INSERT OR UPDATE OR DELETE ON public.invoices
FOR EACH ROW EXECUTE FUNCTION public.audit_row();

CREATE TRIGGER trg_audit_payments
AFTER INSERT OR UPDATE OR DELETE ON public.payments
FOR EACH ROW EXECUTE FUNCTION public.audit_row();

-- 8. Security Definer RPCs

-- Create a 10-minute hold for booking
CREATE OR REPLACE FUNCTION public.create_booking_hold(
  p_screen_id uuid,
  p_start_time timestamptz,
  p_end_time timestamptz,
  p_base_price bigint,
  p_location_multiplier numeric,
  p_daypart_multiplier numeric,
  p_subtotal bigint,
  p_vat_amount bigint,
  p_total_amount bigint,
  p_special_instructions text DEFAULT NULL
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_ref text;
  v_booking_id uuid;
  v_hold_expires timestamptz;
BEGIN
  IF auth.uid() IS NULL THEN
    RAISE EXCEPTION 'Authentication required.';
  END IF;

  v_ref := 'BK-' || to_char(now(), 'YYYY') || '-' || upper(substring(gen_random_uuid()::text, 1, 6));
  v_hold_expires := now() + interval '10 minutes';

  -- Attempt insertion; will fail via exclusion constraint if overlapping slot already exists
  INSERT INTO public.bookings (
    ref,
    customer_id,
    screen_id,
    start_time,
    end_time,
    duration_hours,
    base_price,
    location_multiplier,
    daypart_multiplier,
    subtotal,
    vat_rate,
    vat_amount,
    total_amount,
    payment_status,
    campaign_status,
    hold_expires_at,
    special_instructions
  )
  VALUES (
    v_ref,
    auth.uid(),
    p_screen_id,
    p_start_time,
    p_end_time,
    ROUND(EXTRACT(EPOCH FROM (p_end_time - p_start_time)) / 3600.0, 2),
    p_base_price,
    p_location_multiplier,
    p_daypart_multiplier,
    p_subtotal,
    0.18,
    p_vat_amount,
    p_total_amount,
    'held',
    'pending_upload',
    v_hold_expires,
    p_special_instructions
  )
  RETURNING id INTO v_booking_id;

  RETURN jsonb_build_object(
    'booking_id', v_booking_id,
    'ref', v_ref,
    'expires_at', v_hold_expires
  );
END;
$$;

-- Confirm Booking Payment & Generate Invoice RPC
CREATE OR REPLACE FUNCTION public.confirm_booking_payment(
  p_booking_id uuid,
  p_method public.payment_method_type,
  p_tracking_id text,
  p_merchant_ref text
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_booking public.bookings%ROWTYPE;
  v_invoice_id uuid;
  v_invoice_num text;
  v_payment_id uuid;
BEGIN
  SELECT * INTO v_booking FROM public.bookings WHERE id = p_booking_id;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'Booking not found.';
  END IF;

  IF v_booking.payment_status = 'paid' THEN
    RETURN jsonb_build_object('status', 'already_paid', 'booking_id', p_booking_id);
  END IF;

  -- 1. Update Booking status to paid
  UPDATE public.bookings
  SET payment_status = 'paid',
      hold_expires_at = NULL,
      updated_at = now()
  WHERE id = p_booking_id;

  -- 2. Create Invoice
  v_invoice_num := 'INV-' || to_char(now(), 'YYYY') || '-' || upper(substring(gen_random_uuid()::text, 1, 6));

  INSERT INTO public.invoices (
    number,
    booking_id,
    customer_id,
    subtotal,
    vat_amount,
    total_amount,
    status,
    due_date,
    paid_at
  )
  VALUES (
    v_invoice_num,
    v_booking.id,
    v_booking.customer_id,
    v_booking.subtotal,
    v_booking.vat_amount,
    v_booking.total_amount,
    'paid',
    current_date,
    now()
  )
  RETURNING id INTO v_invoice_id;

  -- 3. Create Payment record
  INSERT INTO public.payments (
    booking_id,
    invoice_id,
    customer_id,
    amount,
    method,
    status,
    pesapal_order_tracking_id,
    pesapal_merchant_reference,
    completed_at
  )
  VALUES (
    v_booking.id,
    v_invoice_id,
    v_booking.customer_id,
    v_booking.total_amount,
    p_method,
    'completed',
    p_tracking_id,
    p_merchant_ref,
    now()
  )
  RETURNING id INTO v_payment_id;

  RETURN jsonb_build_object(
    'booking_id', v_booking.id,
    'invoice_id', v_invoice_id,
    'invoice_number', v_invoice_num,
    'payment_id', v_payment_id
  );
END;
$$;

-- 9. Row Level Security Policies

-- Screens: anyone authenticated or anon can browse active screens
CREATE POLICY "screens_select_public"
ON public.screens
FOR SELECT
TO anon, authenticated
USING (is_active = true);

CREATE POLICY "screens_admin_write"
ON public.screens
FOR ALL
TO authenticated
USING (public.has_role('operations_manager', 'super_admin'));

-- Bookings: Customers can read own bookings; staff roles can read all
CREATE POLICY "bookings_select"
ON public.bookings
FOR SELECT
TO authenticated
USING (
  customer_id = auth.uid() OR
  public.has_role('customer_service_rep', 'sales_executive', 'operations_manager', 'finance', 'ceo', 'super_admin')
);

-- Invoices: Customers can read own invoices; finance / ceo / super_admin read all
CREATE POLICY "invoices_select"
ON public.invoices
FOR SELECT
TO authenticated
USING (
  customer_id = auth.uid() OR
  public.has_role('finance', 'ceo', 'super_admin')
);

-- Payments: Customers can read own payments; finance / ceo / super_admin read all
CREATE POLICY "payments_select"
ON public.payments
FOR SELECT
TO authenticated
USING (
  customer_id = auth.uid() OR
  public.has_role('finance', 'ceo', 'super_admin')
);

-- Webhook events: super_admin only
CREATE POLICY "webhook_events_select"
ON public.webhook_events
FOR SELECT
TO authenticated
USING (public.has_role('super_admin'));

-- 10. Privileges
REVOKE ALL ON public.screens FROM anon, authenticated;
REVOKE ALL ON public.bookings FROM anon, authenticated;
REVOKE ALL ON public.invoices FROM anon, authenticated;
REVOKE ALL ON public.payments FROM anon, authenticated;
REVOKE ALL ON public.webhook_events FROM anon, authenticated;

GRANT SELECT ON public.screens TO anon, authenticated;
GRANT SELECT ON public.bookings TO authenticated;
GRANT SELECT ON public.invoices TO authenticated;
GRANT SELECT ON public.payments TO authenticated;
GRANT SELECT ON public.webhook_events TO authenticated;

GRANT EXECUTE ON FUNCTION public.create_booking_hold TO authenticated;
GRANT EXECUTE ON FUNCTION public.confirm_booking_payment TO authenticated;
