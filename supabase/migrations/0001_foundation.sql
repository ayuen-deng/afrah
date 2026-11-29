-- 0001_foundation.sql
-- Foundation migration: Role definitions, Profiles, RLS policies, Audit log, and Security Definers

-- 1. App Role Enum
CREATE TYPE public.app_role AS ENUM (
  'customer',
  'customer_service_rep',
  'sales_executive',
  'head_of_design',
  'designer',
  'operations_manager',
  'finance',
  'ceo',
  'technician',
  'internal_staff',
  'super_admin'
);

-- 2. Audit Log Table
CREATE TABLE public.audit_log (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  table_name text NOT NULL,
  record_id uuid,
  action text NOT NULL,
  old_data jsonb,
  new_data jsonb,
  performed_by uuid REFERENCES auth.users(id),
  created_at timestamptz NOT NULL DEFAULT now()
);

ALTER TABLE public.audit_log ENABLE ROW LEVEL SECURITY;

-- 3. Profiles Table
CREATE TABLE public.profiles (
  id uuid PRIMARY KEY REFERENCES auth.users(id) ON DELETE CASCADE,
  role public.app_role NOT NULL DEFAULT 'customer',
  full_name text,
  phone text,
  onboarding_completed_at timestamptz,
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now()
);

ALTER TABLE public.profiles ENABLE ROW LEVEL SECURITY;

-- 4. Audit Trigger Function
CREATE OR REPLACE FUNCTION public.audit_row()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
  IF (TG_OP = 'DELETE') THEN
    INSERT INTO public.audit_log (table_name, record_id, action, old_data, performed_by)
    VALUES (TG_TABLE_NAME, OLD.id, 'DELETE', to_jsonb(OLD), auth.uid());
    RETURN OLD;
  ELSIF (TG_OP = 'UPDATE') THEN
    INSERT INTO public.audit_log (table_name, record_id, action, old_data, new_data, performed_by)
    VALUES (TG_TABLE_NAME, NEW.id, 'UPDATE', to_jsonb(OLD), to_jsonb(NEW), auth.uid());
    RETURN NEW;
  ELSIF (TG_OP = 'INSERT') THEN
    INSERT INTO public.audit_log (table_name, record_id, action, new_data, performed_by)
    VALUES (TG_TABLE_NAME, NEW.id, 'INSERT', to_jsonb(NEW), auth.uid());
    RETURN NEW;
  END IF;
  RETURN NULL;
END;
$$;

CREATE TRIGGER trg_audit_profiles
AFTER INSERT OR UPDATE OR DELETE ON public.profiles
FOR EACH ROW EXECUTE FUNCTION public.audit_row();

-- 5. Role Helper Function
CREATE OR REPLACE FUNCTION public.has_role(VARIADIC allowed_roles public.app_role[])
RETURNS boolean
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
  SELECT EXISTS (
    SELECT 1 FROM public.profiles
    WHERE id = auth.uid()
      AND role = ANY(allowed_roles)
  );
$$;

-- 6. Trigger for New User Signup (defaults to customer)
CREATE OR REPLACE FUNCTION public.handle_new_user()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
  INSERT INTO public.profiles (id, role, full_name, phone)
  VALUES (
    NEW.id,
    'customer',
    COALESCE(NEW.raw_user_meta_data->>'full_name', NEW.raw_user_meta_data->>'name', ''),
    COALESCE(NEW.raw_user_meta_data->>'phone', '')
  );
  RETURN NEW;
END;
$$;

CREATE TRIGGER on_auth_user_created
AFTER INSERT ON auth.users
FOR EACH ROW EXECUTE FUNCTION public.handle_new_user();

-- 7. Admin Set Role Function (super_admin only)
CREATE OR REPLACE FUNCTION public.admin_set_role(target_user_id uuid, new_role public.app_role)
RETURNS void
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
  IF NOT public.has_role('super_admin') THEN
    RAISE EXCEPTION 'Access denied: super_admin role required.';
  END IF;

  UPDATE public.profiles
  SET role = new_role,
      updated_at = now()
  WHERE id = target_user_id;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'User not found.';
  END IF;
END;
$$;

-- 8. Row Level Security Policies

-- Profiles:
-- User reads own row; operations_manager, ceo, super_admin read all
CREATE POLICY "profiles_select"
ON public.profiles
FOR SELECT
TO authenticated
USING (
  id = auth.uid() OR
  public.has_role('operations_manager', 'ceo', 'super_admin')
);

-- Users can only update their own full_name and phone
CREATE POLICY "profiles_update_own"
ON public.profiles
FOR UPDATE
TO authenticated
USING (id = auth.uid())
WITH CHECK (id = auth.uid());

-- Prevent direct update of role column by non-super-admins via trigger check
CREATE OR REPLACE FUNCTION public.prevent_role_and_immutable_updates()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
  IF (NEW.role IS DISTINCT FROM OLD.role) THEN
    -- Only allow if called within administrative context or raised
    IF NOT public.has_role('super_admin') THEN
      RAISE EXCEPTION 'Cannot modify role directly.';
    END IF;
  END IF;
  RETURN NEW;
END;
$$;

CREATE TRIGGER trg_protect_profile_fields
BEFORE UPDATE ON public.profiles
FOR EACH ROW EXECUTE FUNCTION public.prevent_role_and_immutable_updates();

-- Audit log:
-- super_admin and ceo can read audit logs
CREATE POLICY "audit_log_select"
ON public.audit_log
FOR SELECT
TO authenticated
USING (public.has_role('super_admin', 'ceo'));

-- No direct write path from client/authenticated users on audit_log
-- (All writes go through security definer trigger)

-- 9. Privileges and Permissions
REVOKE ALL ON public.profiles FROM anon, authenticated;
REVOKE ALL ON public.audit_log FROM anon, authenticated;

GRANT SELECT ON public.profiles TO authenticated;
GRANT UPDATE(full_name, phone) ON public.profiles TO authenticated;

GRANT SELECT ON public.audit_log TO authenticated;

GRANT EXECUTE ON FUNCTION public.has_role(VARIADIC public.app_role[]) TO authenticated;
GRANT EXECUTE ON FUNCTION public.admin_set_role(uuid, public.app_role) TO authenticated;
