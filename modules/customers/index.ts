import { createClient } from "@/lib/supabase/client";

export interface CustomerQueryInput {
  customerId?: string;
  contactName: string;
  contactEmail?: string;
  contactPhone?: string;
  channel?: string;
  subject: string;
  description: string;
}

export async function createQuery(
  input: CustomerQueryInput
): Promise<{ ok: boolean; data?: any; error?: string }> {
  const supabase = createClient();

  const { data, error } = await supabase
    .from("queries")
    .insert({
      customer_id: input.customerId || null,
      contact_name: input.contactName,
      contact_email: input.contactEmail || null,
      contact_phone: input.contactPhone || null,
      channel: input.channel || "phone",
      subject: input.subject,
      description: input.description,
      status: "open",
    })
    .select()
    .single();

  if (error || !data) {
    return { ok: false, error: error?.message || "Failed to log query." };
  }

  return { ok: true, data };
}

export async function getQueries(): Promise<any[]> {
  const supabase = createClient();
  const { data, error } = await supabase
    .from("queries")
    .select("*, profiles(*)")
    .order("created_at", { ascending: false });

  if (error || !data) {
    return [];
  }

  return data;
}

export async function logVisitor(input: {
  fullName: string;
  company?: string;
  phone: string;
  purpose: string;
  hostEmployeeId?: string;
  notes?: string;
}): Promise<{ ok: boolean; data?: any; error?: string }> {
  const supabase = createClient();
  const {
    data: { user },
  } = await supabase.auth.getUser();

  const { data, error } = await supabase
    .from("visitors")
    .insert({
      full_name: input.fullName,
      company: input.company || null,
      phone: input.phone,
      purpose: input.purpose,
      host_employee_id: input.hostEmployeeId || null,
      notes: input.notes || null,
      created_by: user?.id || null,
    })
    .select()
    .single();

  if (error || !data) {
    return { ok: false, error: error?.message || "Failed to log visitor." };
  }

  return { ok: true, data };
}
