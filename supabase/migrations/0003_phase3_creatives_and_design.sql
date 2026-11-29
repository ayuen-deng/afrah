-- 0003_phase3_creatives_and_design.sql
-- Phase 3: Creatives, Approvals, Brand Assets, Design Tasks, and Revisions

-- 1. Enums
CREATE TYPE public.creative_asset_type AS ENUM (
  'image',
  'video'
);

CREATE TYPE public.creative_review_status AS ENUM (
  'pending_review',
  'approved',
  'revision_requested',
  'rejected'
);

CREATE TYPE public.design_task_status AS ENUM (
  'to_do',
  'in_progress',
  'in_review',
  'done'
);

CREATE TYPE public.task_priority AS ENUM (
  'low',
  'medium',
  'high',
  'urgent'
);

-- 2. Creatives / Customer Uploads Table
CREATE TABLE public.creatives (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  booking_id uuid NOT NULL REFERENCES public.bookings(id) ON DELETE CASCADE,
  customer_id uuid NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
  file_name text NOT NULL,
  file_url text NOT NULL,
  file_size_mb numeric(6, 2) NOT NULL,
  asset_type public.creative_asset_type NOT NULL DEFAULT 'image',
  resolution text NOT NULL DEFAULT '1920×1080',
  duration_seconds integer,
  status public.creative_review_status NOT NULL DEFAULT 'pending_review',
  rejection_reason text,
  revision_notes text,
  reviewed_by uuid REFERENCES public.profiles(id) ON DELETE SET NULL,
  reviewed_at timestamptz,
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now()
);

ALTER TABLE public.creatives ENABLE ROW LEVEL SECURITY;

-- 3. Brand Assets (Customer Library)
CREATE TABLE public.brand_assets (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  customer_id uuid NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
  name text NOT NULL,
  file_url text NOT NULL,
  file_size_mb numeric(6, 2) NOT NULL,
  file_type text NOT NULL DEFAULT 'PNG',
  category text NOT NULL DEFAULT 'logo',
  created_at timestamptz NOT NULL DEFAULT now()
);

ALTER TABLE public.brand_assets ENABLE ROW LEVEL SECURITY;

-- 4. Design Tasks Table
CREATE TABLE public.design_tasks (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  booking_id uuid REFERENCES public.bookings(id) ON DELETE SET NULL,
  creative_id uuid REFERENCES public.creatives(id) ON DELETE SET NULL,
  title text NOT NULL,
  campaign_name text NOT NULL,
  client_name text NOT NULL,
  screen_dimensions text NOT NULL DEFAULT '1920×1080',
  priority public.task_priority NOT NULL DEFAULT 'medium',
  status public.design_task_status NOT NULL DEFAULT 'to_do',
  deadline date,
  assigned_to uuid REFERENCES public.profiles(id) ON DELETE SET NULL,
  assigned_by uuid REFERENCES public.profiles(id) ON DELETE SET NULL,
  brief_json jsonb,
  instructions text,
  completed_at timestamptz,
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now()
);

ALTER TABLE public.design_tasks ENABLE ROW LEVEL SECURITY;

-- 5. Task Revisions & Internal Discussion
CREATE TABLE public.task_revisions (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  task_id uuid NOT NULL REFERENCES public.design_tasks(id) ON DELETE CASCADE,
  author_id uuid NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
  comment text NOT NULL,
  asset_url text,
  created_at timestamptz NOT NULL DEFAULT now()
);

ALTER TABLE public.task_revisions ENABLE ROW LEVEL SECURITY;

-- 6. Audit Triggers
CREATE TRIGGER trg_audit_creatives
AFTER INSERT OR UPDATE OR DELETE ON public.creatives
FOR EACH ROW EXECUTE FUNCTION public.audit_row();

CREATE TRIGGER trg_audit_brand_assets
AFTER INSERT OR UPDATE OR DELETE ON public.brand_assets
FOR EACH ROW EXECUTE FUNCTION public.audit_row();

CREATE TRIGGER trg_audit_design_tasks
AFTER INSERT OR UPDATE OR DELETE ON public.design_tasks
FOR EACH ROW EXECUTE FUNCTION public.audit_row();

-- 7. Security Definer RPCs

-- Approve or Request Revision for a Creative
CREATE OR REPLACE FUNCTION public.review_creative(
  p_creative_id uuid,
  p_status public.creative_review_status,
  p_rejection_reason text DEFAULT NULL,
  p_revision_notes text DEFAULT NULL
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_booking_id uuid;
  v_new_campaign_status public.campaign_lifecycle_status;
BEGIN
  IF NOT public.has_role('head_of_design', 'designer', 'super_admin') THEN
    RAISE EXCEPTION 'Access denied: Design team privileges required.';
  END IF;

  SELECT booking_id INTO v_booking_id
  FROM public.creatives
  WHERE id = p_creative_id;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'Creative asset not found.';
  END IF;

  -- Update Creative
  UPDATE public.creatives
  SET status = p_status,
      rejection_reason = p_rejection_reason,
      revision_notes = p_revision_notes,
      reviewed_by = auth.uid(),
      reviewed_at = now(),
      updated_at = now()
  WHERE id = p_creative_id;

  -- Propagate status to campaign lifecycle on booking
  IF p_status = 'approved' THEN
    v_new_campaign_status := 'approved';
  ELSIF p_status = 'rejected' THEN
    v_new_campaign_status := 'rejected';
  ELSE
    v_new_campaign_status := 'pending_upload';
  END IF;

  UPDATE public.bookings
  SET campaign_status = v_new_campaign_status,
      updated_at = now()
  WHERE id = v_booking_id;

  RETURN jsonb_build_object(
    'creative_id', p_creative_id,
    'status', p_status,
    'campaign_status', v_new_campaign_status
  );
END;
$$;

-- 8. Row Level Security Policies

-- Creatives:
-- Customer reads and uploads their own creatives
CREATE POLICY "creatives_customer_select"
ON public.creatives
FOR SELECT
TO authenticated
USING (
  customer_id = auth.uid() OR
  public.has_role('head_of_design', 'designer', 'operations_manager', 'ceo', 'super_admin')
);

CREATE POLICY "creatives_customer_insert"
ON public.creatives
FOR INSERT
TO authenticated
WITH CHECK (customer_id = auth.uid());

CREATE POLICY "creatives_design_update"
ON public.creatives
FOR UPDATE
TO authenticated
USING (
  customer_id = auth.uid() OR
  public.has_role('head_of_design', 'designer', 'super_admin')
);

-- Brand Assets:
-- Customer owns and manages their own brand assets
CREATE POLICY "brand_assets_owner"
ON public.brand_assets
FOR ALL
TO authenticated
USING (customer_id = auth.uid())
WITH CHECK (customer_id = auth.uid());

-- Design team can read customer brand assets
CREATE POLICY "brand_assets_design_read"
ON public.brand_assets
FOR SELECT
TO authenticated
USING (public.has_role('head_of_design', 'designer', 'super_admin'));

-- Design Tasks:
-- Design team and management read and manage design tasks
CREATE POLICY "design_tasks_access"
ON public.design_tasks
FOR ALL
TO authenticated
USING (
  public.has_role('head_of_design', 'designer', 'operations_manager', 'ceo', 'super_admin')
);

-- Task Revisions:
CREATE POLICY "task_revisions_access"
ON public.task_revisions
FOR ALL
TO authenticated
USING (
  public.has_role('head_of_design', 'designer', 'super_admin')
);

-- 9. Privileges
REVOKE ALL ON public.creatives FROM anon, authenticated;
REVOKE ALL ON public.brand_assets FROM anon, authenticated;
REVOKE ALL ON public.design_tasks FROM anon, authenticated;
REVOKE ALL ON public.task_revisions FROM anon, authenticated;

GRANT SELECT, INSERT, UPDATE ON public.creatives TO authenticated;
GRANT ALL ON public.brand_assets TO authenticated;
GRANT ALL ON public.design_tasks TO authenticated;
GRANT ALL ON public.task_revisions TO authenticated;

GRANT EXECUTE ON FUNCTION public.review_creative TO authenticated;
