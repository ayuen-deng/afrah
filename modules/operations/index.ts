import { createClient } from "@/lib/supabase/client";

export interface EmployeeProfile {
  id?: string;
  profile_id: string;
  employee_code: string;
  department: string;
  job_title: string;
  employment_type?: "full_time" | "part_time" | "contract" | "intern";
  employment_status?: "active" | "on_leave" | "suspended" | "terminated";
  date_of_joining?: string;
  national_id_nin?: string;
  nssf_number?: string;
  tin_number?: string;
  bank_name?: string;
  bank_account_number?: string;
  emergency_contact_name?: string;
  emergency_contact_phone?: string;
}

export interface LeaveRequestPayload {
  employee_id: string;
  leave_type: "annual" | "sick" | "maternity" | "paternity" | "compassionate" | "unpaid";
  start_date: string;
  end_date: string;
  days_count: number;
  reason: string;
}

export interface ScreenFaultPayload {
  screen_id: string;
  title: string;
  description: string;
  severity?: "low" | "medium" | "high" | "critical";
  photo_url?: string;
}

export interface MaintenanceLogPayload {
  screen_id: string;
  fault_id?: string;
  maintenance_type: "preventive" | "corrective" | "inspection" | "cleaning" | "firmware_update";
  action_taken: string;
  parts_replaced?: string;
  cost?: number; // integer UGX
  before_photo_url?: string;
  after_photo_url?: string;
}

export async function submitScreenFault(
  fault: ScreenFaultPayload
): Promise<{ ok: boolean; data?: any; error?: string }> {
  const supabase = createClient();
  const { data: userRes, error: userErr } = await supabase.auth.getUser();

  if (userErr || !userRes.user) {
    return { ok: false, error: "Unauthenticated." };
  }

  const { data, error } = await supabase
    .from("screen_faults")
    .insert({
      screen_id: fault.screen_id,
      title: fault.title,
      description: fault.description,
      severity: fault.severity || "medium",
      photo_url: fault.photo_url || null,
      reported_by: userRes.user.id,
      status: "reported",
    })
    .select()
    .single();

  if (error) {
    return { ok: false, error: error.message };
  }

  return { ok: true, data };
}

export async function assignFaultToTechnician(
  faultId: string,
  technicianId: string
): Promise<{ ok: boolean; data?: any; error?: string }> {
  const supabase = createClient();

  const { data, error } = await supabase.rpc("assign_fault_to_technician", {
    p_fault_id: faultId,
    p_technician_id: technicianId,
  });

  if (error) {
    return { ok: false, error: error.message };
  }

  return { ok: true, data };
}

export async function recordMaintenanceLog(
  log: MaintenanceLogPayload
): Promise<{ ok: boolean; data?: any; error?: string }> {
  const supabase = createClient();

  const { data, error } = await supabase.rpc("complete_maintenance_log", {
    p_screen_id: log.screen_id,
    p_fault_id: log.fault_id || null,
    p_type: log.maintenance_type,
    p_action_taken: log.action_taken,
    p_parts_replaced: log.parts_replaced || null,
    p_cost: Math.round(log.cost || 0),
    p_before_photo: log.before_photo_url || null,
    p_after_photo: log.after_photo_url || null,
  });

  if (error) {
    return { ok: false, error: error.message };
  }

  return { ok: true, data };
}

export async function submitLeaveRequest(
  leave: LeaveRequestPayload
): Promise<{ ok: boolean; data?: any; error?: string }> {
  const supabase = createClient();

  const { data, error } = await supabase
    .from("leave_requests")
    .insert({
      employee_id: leave.employee_id,
      leave_type: leave.leave_type,
      start_date: leave.start_date,
      end_date: leave.end_date,
      days_count: leave.days_count,
      reason: leave.reason,
      status: "pending",
    })
    .select()
    .single();

  if (error) {
    return { ok: false, error: error.message };
  }

  return { ok: true, data };
}
