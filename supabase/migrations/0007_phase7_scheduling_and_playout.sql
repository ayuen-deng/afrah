-- 0007_phase7_scheduling_and_playout.sql
-- Phase 7: Scheduling, CMS Playout & Proof of Play
-- Tables: playlists, playlist_items, playout_schedules, play_logs, pop_certificates

-- 1. Enums
CREATE TYPE public.playlist_status AS ENUM (
  'draft',
  'active',
  'archived'
);

CREATE TYPE public.playout_mode AS ENUM (
  'loop',
  'time_targeted',
  'takeover',
  'emergency'
);

CREATE TYPE public.play_status AS ENUM (
  'success',
  'interrupted',
  'failed'
);

-- 2. Playlists Table
CREATE TABLE public.playlists (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  screen_id uuid NOT NULL REFERENCES public.screens(id) ON DELETE CASCADE,
  name text NOT NULL,
  status public.playlist_status NOT NULL DEFAULT 'draft',
  total_duration_seconds integer NOT NULL DEFAULT 0,
  loop_interval_seconds integer NOT NULL DEFAULT 60,
  created_by uuid NOT NULL REFERENCES public.profiles(id) ON DELETE RESTRICT,
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now()
);

ALTER TABLE public.playlists ENABLE ROW LEVEL SECURITY;

-- 3. Playlist Items (Slots inside the screen's loop)
CREATE TABLE public.playlist_items (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  playlist_id uuid NOT NULL REFERENCES public.playlists(id) ON DELETE CASCADE,
  creative_id uuid NOT NULL REFERENCES public.creatives(id) ON DELETE RESTRICT,
  booking_id uuid REFERENCES public.bookings(id) ON DELETE SET NULL,
  position integer NOT NULL DEFAULT 1,
  duration_seconds integer NOT NULL DEFAULT 10,
  mode public.playout_mode NOT NULL DEFAULT 'loop',
  is_active boolean NOT NULL DEFAULT true,
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now()
);

ALTER TABLE public.playlist_items ENABLE ROW LEVEL SECURITY;

-- 4. Playout Schedules (Timing window and active periods)
CREATE TABLE public.playout_schedules (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  playlist_id uuid NOT NULL REFERENCES public.playlists(id) ON DELETE CASCADE,
  screen_id uuid NOT NULL REFERENCES public.screens(id) ON DELETE CASCADE,
  start_time timestamptz NOT NULL,
  end_time timestamptz NOT NULL,
  day_of_week integer[], -- 0 = Sunday, 1 = Monday, etc.
  is_published boolean NOT NULL DEFAULT false,
  published_at timestamptz,
  published_by uuid REFERENCES public.profiles(id) ON DELETE SET NULL,
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now(),
  CONSTRAINT valid_schedule_range CHECK (end_time > start_time)
);

ALTER TABLE public.playout_schedules ENABLE ROW LEVEL SECURITY;

-- 5. Play Logs (Proof of Play verification from hardware/Raspberry Pi players)
CREATE TABLE public.play_logs (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  screen_id uuid NOT NULL REFERENCES public.screens(id) ON DELETE RESTRICT,
  creative_id uuid NOT NULL REFERENCES public.creatives(id) ON DELETE RESTRICT,
  booking_id uuid REFERENCES public.bookings(id) ON DELETE SET NULL,
  played_at timestamptz NOT NULL DEFAULT now(),
  duration_played_seconds integer NOT NULL,
  status public.play_status NOT NULL DEFAULT 'success',
  device_hardware_id text,
  captured_frame_url text, -- Camera snapshot confirmation
  created_at timestamptz NOT NULL DEFAULT now()
);

ALTER TABLE public.play_logs ENABLE ROW LEVEL SECURITY;

-- 6. Proof of Play (PoP) Certificates (Generated for clients to verify delivery)
CREATE TABLE public.pop_certificates (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  booking_id uuid NOT NULL REFERENCES public.bookings(id) ON DELETE RESTRICT UNIQUE,
  certificate_number text NOT NULL UNIQUE,
  total_impressions_delivered bigint NOT NULL,
  total_seconds_played bigint NOT NULL,
  uptime_percentage numeric(5, 2) NOT NULL DEFAULT 100.00,
  pdf_url text,
  generated_at timestamptz NOT NULL DEFAULT now()
);

ALTER TABLE public.pop_certificates ENABLE ROW LEVEL SECURITY;

-- 7. Audit Triggers
CREATE TRIGGER trg_audit_playlists
AFTER INSERT OR UPDATE OR DELETE ON public.playlists
FOR EACH ROW EXECUTE FUNCTION public.audit_row();

CREATE TRIGGER trg_audit_playlist_items
AFTER INSERT OR UPDATE OR DELETE ON public.playlist_items
FOR EACH ROW EXECUTE FUNCTION public.audit_row();

CREATE TRIGGER trg_audit_playout_schedules
AFTER INSERT OR UPDATE OR DELETE ON public.playout_schedules
FOR EACH ROW EXECUTE FUNCTION public.audit_row();

-- 8. Security Definer RPCs

-- Ingest Play Log from Playout Client
CREATE OR REPLACE FUNCTION public.log_playout_event(
  p_screen_id uuid,
  p_creative_id uuid,
  p_booking_id uuid,
  p_duration integer,
  p_status public.play_status,
  p_hardware_id text,
  p_captured_frame text
)
RETURNS uuid
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_log_id uuid;
BEGIN
  -- Playout device can report event with valid authenticated session or technician role
  IF NOT (
    public.has_role('technician', 'operations_manager', 'super_admin')
    OR auth.role() = 'authenticated'
  ) THEN
    RAISE EXCEPTION 'Access denied: Unable to ingest play log.';
  END IF;

  INSERT INTO public.play_logs (
    screen_id,
    creative_id,
    booking_id,
    duration_played_seconds,
    status,
    device_hardware_id,
    captured_frame_url
  ) VALUES (
    p_screen_id,
    p_creative_id,
    p_booking_id,
    p_duration,
    p_status,
    p_hardware_id,
    p_captured_frame
  ) RETURNING id INTO v_log_id;

  RETURN v_log_id;
END;
$$;

-- 9. Row Level Security Policies

-- Playlists:
CREATE POLICY "playlists_read"
ON public.playlists
FOR SELECT
TO authenticated
USING (public.has_role('operations_manager', 'head_of_design', 'designer', 'super_admin', 'technician'));

CREATE POLICY "playlists_write"
ON public.playlists
FOR ALL
TO authenticated
USING (public.has_role('operations_manager', 'super_admin', 'head_of_design'));

-- Playlist items:
CREATE POLICY "playlist_items_read"
ON public.playlist_items
FOR SELECT
TO authenticated
USING (public.has_role('operations_manager', 'head_of_design', 'designer', 'super_admin', 'technician'));

CREATE POLICY "playlist_items_write"
ON public.playlist_items
FOR ALL
TO authenticated
USING (public.has_role('operations_manager', 'super_admin', 'head_of_design'));

-- Playout schedules:
CREATE POLICY "playout_schedules_read"
ON public.playout_schedules
FOR SELECT
TO authenticated
USING (public.has_role('operations_manager', 'technician', 'super_admin', 'ceo'));

CREATE POLICY "playout_schedules_write"
ON public.playout_schedules
FOR ALL
TO authenticated
USING (public.has_role('operations_manager', 'super_admin'));

-- Play logs:
CREATE POLICY "play_logs_read"
ON public.play_logs
FOR SELECT
TO authenticated
USING (
  public.has_role('operations_manager', 'technician', 'super_admin', 'ceo', 'sales_executive')
  OR booking_id IN (SELECT id FROM public.bookings WHERE customer_id = auth.uid())
);

CREATE POLICY "play_logs_insert"
ON public.play_logs
FOR INSERT
TO authenticated
WITH CHECK (true);

-- PoP certificates:
CREATE POLICY "pop_certificates_read"
ON public.pop_certificates
FOR SELECT
TO authenticated
USING (
  public.has_role('operations_manager', 'super_admin', 'ceo', 'sales_executive', 'finance')
  OR booking_id IN (SELECT id FROM public.bookings WHERE customer_id = auth.uid())
);

CREATE POLICY "pop_certificates_write"
ON public.pop_certificates
FOR ALL
TO authenticated
USING (public.has_role('operations_manager', 'super_admin'));

-- 10. Privileges
REVOKE ALL ON public.playlists FROM anon, authenticated;
REVOKE ALL ON public.playlist_items FROM anon, authenticated;
REVOKE ALL ON public.playout_schedules FROM anon, authenticated;
REVOKE ALL ON public.play_logs FROM anon, authenticated;
REVOKE ALL ON public.pop_certificates FROM anon, authenticated;

GRANT ALL ON public.playlists TO authenticated;
GRANT ALL ON public.playlist_items TO authenticated;
GRANT ALL ON public.playout_schedules TO authenticated;
GRANT SELECT, INSERT ON public.play_logs TO authenticated;
GRANT SELECT, INSERT, UPDATE ON public.pop_certificates TO authenticated;

GRANT EXECUTE ON FUNCTION public.log_playout_event TO authenticated;
