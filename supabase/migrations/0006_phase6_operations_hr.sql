-- 0006_phase6_operations_hr.sql
-- Phase 6: Operations, HR, & Field Technicians
-- Tables: employees, leave_requests, attendance, assets, screen_faults, maintenance_logs

-- 1. Enums
CREATE TYPE public.employment_type AS ENUM (
  'full_time',
  'part_time',
  'contract',
  'intern'
);

CREATE TYPE public.employment_status AS ENUM (
  'active',
  'on_leave',
  'suspended',
  'terminated'
);

CREATE TYPE public.leave_type AS ENUM (
  'annual',
  'sick',
  'maternity',
  'paternity',
  'compassionate',
  'unpaid'
);

CREATE TYPE public.leave_status AS ENUM (
  'pending',
  'approved',
  'rejected',
  'cancelled'
);

CREATE TYPE public.asset_status AS ENUM (
  'in_service',
  'in_storage',
  'under_maintenance',
  'damaged',
  'decommissioned'
);

CREATE TYPE public.fault_severity AS ENUM (
  'low',
  'medium',
  'high',
  'critical'
);

CREATE TYPE public.fault_status AS ENUM (
  'reported',
  'assigned',
  'in_progress',
  'resolved',
  'closed'
);

CREATE TYPE public.maintenance_type AS ENUM (
  'preventive',
  'corrective',
  'inspection',
  'cleaning',
  'firmware_update'
);

-- 2. Employees HR Profile Table
CREATE TABLE public.employees (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  profile_id uuid NOT NULL REFERENCES public.profiles(id) ON DELETE RESTRICT UNIQUE,
  employee_code text NOT NULL UNIQUE,
  department text NOT NULL,
  job_title text NOT NULL,
  employment_type public.employment_type NOT NULL DEFAULT 'full_time',
  employment_status public.employment_status NOT NULL DEFAULT 'active',
  date_of_joining date NOT NULL DEFAULT CURRENT_DATE,
  national_id_nin text,
  nssf_number text,
  tin_number text,
  bank_name text,
  bank_account_number text,
  emergency_contact_name text,
  emergency_contact_phone text,
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now()
);

ALTER TABLE public.employees ENABLE ROW LEVEL SECURITY;

-- 3. Leave Requests Table
CREATE TABLE public.leave_requests (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  employee_id uuid NOT NULL REFERENCES public.employees(id) ON DELETE RESTRICT,
  leave_type public.leave_type NOT NULL,
  start_date date NOT NULL,
  end_date date NOT NULL,
  days_count integer NOT NULL,
  reason text NOT NULL,
  status public.leave_status NOT NULL DEFAULT 'pending',
  approved_by uuid REFERENCES public.profiles(id) ON DELETE SET NULL,
  approved_at timestamptz,
  rejection_reason text,
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now(),
  CONSTRAINT valid_leave_dates CHECK (end_date >= start_date),
  CONSTRAINT positive_days CHECK (days_count > 0)
);

ALTER TABLE public.leave_requests ENABLE ROW LEVEL SECURITY;

-- 4. Attendance Records
CREATE TABLE public.attendance (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  employee_id uuid NOT NULL REFERENCES public.employees(id) ON DELETE RESTRICT,
  work_date date NOT NULL DEFAULT CURRENT_DATE,
  clock_in timestamptz NOT NULL DEFAULT now(),
  clock_out timestamptz,
  ip_address text,
  notes text,
  created_at timestamptz NOT NULL DEFAULT now(),
  CONSTRAINT unique_employee_daily_attendance UNIQUE (employee_id, work_date)
);

ALTER TABLE public.attendance ENABLE ROW LEVEL SECURITY;

-- 5. Physical Assets Table (Billboard modules, controllers, ladders, generators, vehicles)
CREATE TABLE public.assets (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  asset_tag text NOT NULL UNIQUE,
  name text NOT NULL,
  category text NOT NULL,
  screen_id uuid REFERENCES public.screens(id) ON DELETE SET NULL,
  serial_number text,
  purchase_date date,
  purchase_cost bigint, -- integer UGX
  status public.asset_status NOT NULL DEFAULT 'in_service',
  assigned_to uuid REFERENCES public.profiles(id) ON DELETE SET NULL,
  notes text,
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now()
);

ALTER TABLE public.assets ENABLE ROW LEVEL SECURITY;

-- 6. Screen Faults Table (Issues reported on digital screens)
CREATE TABLE public.screen_faults (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  screen_id uuid NOT NULL REFERENCES public.screens(id) ON DELETE RESTRICT,
  title text NOT NULL,
  description text NOT NULL,
  severity public.fault_severity NOT NULL DEFAULT 'medium',
  status public.fault_status NOT NULL DEFAULT 'reported',
  reported_by uuid NOT NULL REFERENCES public.profiles(id) ON DELETE RESTRICT,
  assigned_technician uuid REFERENCES public.profiles(id) ON DELETE SET NULL,
  photo_url text,
  resolved_at timestamptz,
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now()
);

ALTER TABLE public.screen_faults ENABLE ROW LEVEL SECURITY;

-- 7. Maintenance Logs Table (Field visits, corrective/preventive actions)
CREATE TABLE public.maintenance_logs (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  screen_id uuid NOT NULL REFERENCES public.screens(id) ON DELETE RESTRICT,
  fault_id uuid REFERENCES public.screen_faults(id) ON DELETE SET NULL,
  technician_id uuid NOT NULL REFERENCES public.profiles(id) ON DELETE RESTRICT,
  maintenance_type public.maintenance_type NOT NULL DEFAULT 'inspection',
  action_taken text NOT NULL,
  parts_replaced text,
  cost bigint NOT NULL DEFAULT 0, -- integer UGX
  before_photo_url text,
  after_photo_url text,
  verified_by uuid REFERENCES public.profiles(id) ON DELETE SET NULL,
  verified_at timestamptz,
  created_at timestamptz NOT NULL DEFAULT now()
);

ALTER TABLE public.maintenance_logs ENABLE ROW LEVEL SECURITY;

-- 8. Audit Triggers
CREATE TRIGGER trg_audit_employees
AFTER INSERT OR UPDATE OR DELETE ON public.employees
FOR EACH ROW EXECUTE FUNCTION public.audit_row();

CREATE TRIGGER trg_audit_leave_requests
AFTER INSERT OR UPDATE OR DELETE ON public.leave_requests
FOR EACH ROW EXECUTE FUNCTION public.audit_row();

CREATE TRIGGER trg_audit_assets
AFTER INSERT OR UPDATE OR DELETE ON public.assets
FOR EACH ROW EXECUTE FUNCTION public.audit_row();

CREATE TRIGGER trg_audit_screen_faults
AFTER INSERT OR UPDATE OR DELETE ON public.screen_faults
FOR EACH ROW EXECUTE FUNCTION public.audit_row();

CREATE TRIGGER trg_audit_maintenance_logs
AFTER INSERT OR UPDATE OR DELETE ON public.maintenance_logs
FOR EACH ROW EXECUTE FUNCTION public.audit_row();

-- 9. Security Definer RPCs

-- Assign Fault to Technician
CREATE OR REPLACE FUNCTION public.assign_fault_to_technician(
  p_fault_id uuid,
  p_technician_id uuid
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
  IF NOT public.has_role('operations_manager', 'super_admin') THEN
    RAISE EXCEPTION 'Access denied: Operations Manager or Super Admin role required.';
  END IF;

  UPDATE public.screen_faults
  SET assigned_technician = p_technician_id,
      status = 'assigned',
      updated_at = now()
  WHERE id = p_fault_id;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'Fault record not found.';
  END IF;

  RETURN jsonb_build_object(
    'fault_id', p_fault_id,
    'assigned_technician', p_technician_id,
    'status', 'assigned'
  );
END;
$$;

-- Complete Maintenance Log and Resolve Fault
CREATE OR REPLACE FUNCTION public.complete_maintenance_log(
  p_screen_id uuid,
  p_fault_id uuid,
  p_type public.maintenance_type,
  p_action_taken text,
  p_parts_replaced text,
  p_cost bigint,
  p_before_photo text,
  p_after_photo text
)
RETURNS uuid
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_log_id uuid;
BEGIN
  IF NOT public.has_role('technician', 'operations_manager', 'super_admin') THEN
    RAISE EXCEPTION 'Access denied: Technician or Operations privileges required.';
  END IF;

  INSERT INTO public.maintenance_logs (
    screen_id,
    fault_id,
    technician_id,
    maintenance_type,
    action_taken,
    parts_replaced,
    cost,
    before_photo_url,
    after_photo_url
  ) VALUES (
    p_screen_id,
    p_fault_id,
    auth.uid(),
    p_type,
    p_action_taken,
    p_parts_replaced,
    p_cost,
    p_before_photo,
    p_after_photo
  ) RETURNING id INTO v_log_id;

  -- If tied to a fault, update fault status to resolved
  IF p_fault_id IS NOT NULL THEN
    UPDATE public.screen_faults
    SET status = 'resolved',
        resolved_at = now(),
        updated_at = now()
    WHERE id = p_fault_id;
  END IF;

  RETURN v_log_id;
END;
$$;

-- 10. Row Level Security Policies

-- Employees:
CREATE POLICY "employees_read"
ON public.employees
FOR SELECT
TO authenticated
USING (
  public.has_role('operations_manager', 'ceo', 'super_admin', 'finance')
  OR profile_id = auth.uid()
);

CREATE POLICY "employees_modify"
ON public.employees
FOR ALL
TO authenticated
USING (public.has_role('operations_manager', 'ceo', 'super_admin'));

-- Leave requests:
CREATE POLICY "leave_requests_read"
ON public.leave_requests
FOR SELECT
TO authenticated
USING (
  public.has_role('operations_manager', 'ceo', 'super_admin')
  OR employee_id IN (SELECT id FROM public.employees WHERE profile_id = auth.uid())
);

CREATE POLICY "leave_requests_submit"
ON public.leave_requests
FOR INSERT
TO authenticated
WITH CHECK (
  employee_id IN (SELECT id FROM public.employees WHERE profile_id = auth.uid())
);

CREATE POLICY "leave_requests_manage"
ON public.leave_requests
FOR UPDATE
TO authenticated
USING (public.has_role('operations_manager', 'ceo', 'super_admin'));

-- Attendance:
CREATE POLICY "attendance_read"
ON public.attendance
FOR SELECT
TO authenticated
USING (
  public.has_role('operations_manager', 'super_admin', 'finance')
  OR employee_id IN (SELECT id FROM public.employees WHERE profile_id = auth.uid())
);

CREATE POLICY "attendance_insert"
ON public.attendance
FOR INSERT
TO authenticated
WITH CHECK (
  employee_id IN (SELECT id FROM public.employees WHERE profile_id = auth.uid())
);

-- Assets:
CREATE POLICY "assets_access"
ON public.assets
FOR ALL
TO authenticated
USING (public.has_role('operations_manager', 'technician', 'super_admin', 'finance'));

-- Screen faults:
CREATE POLICY "screen_faults_read"
ON public.screen_faults
FOR SELECT
TO authenticated
USING (true); -- Publicly viewable by authenticated staff/clients

CREATE POLICY "screen_faults_submit"
ON public.screen_faults
FOR INSERT
TO authenticated
WITH CHECK (reported_by = auth.uid());

CREATE POLICY "screen_faults_update"
ON public.screen_faults
FOR UPDATE
TO authenticated
USING (public.has_role('operations_manager', 'technician', 'super_admin'));

-- Maintenance logs:
CREATE POLICY "maintenance_logs_read"
ON public.maintenance_logs
FOR SELECT
TO authenticated
USING (public.has_role('operations_manager', 'technician', 'super_admin', 'finance'));

CREATE POLICY "maintenance_logs_insert"
ON public.maintenance_logs
FOR INSERT
TO authenticated
WITH CHECK (technician_id = auth.uid() OR public.has_role('operations_manager', 'super_admin'));

-- 11. Privileges
REVOKE ALL ON public.employees FROM anon, authenticated;
REVOKE ALL ON public.leave_requests FROM anon, authenticated;
REVOKE ALL ON public.attendance FROM anon, authenticated;
REVOKE ALL ON public.assets FROM anon, authenticated;
REVOKE ALL ON public.screen_faults FROM anon, authenticated;
REVOKE ALL ON public.maintenance_logs FROM anon, authenticated;

GRANT SELECT ON public.employees TO authenticated;
GRANT ALL ON public.employees TO authenticated;
GRANT ALL ON public.leave_requests TO authenticated;
GRANT ALL ON public.attendance TO authenticated;
GRANT ALL ON public.assets TO authenticated;
GRANT SELECT, INSERT, UPDATE ON public.screen_faults TO authenticated;
GRANT SELECT, INSERT, UPDATE ON public.maintenance_logs TO authenticated;

GRANT EXECUTE ON FUNCTION public.assign_fault_to_technician TO authenticated;
GRANT EXECUTE ON FUNCTION public.complete_maintenance_log TO authenticated;
