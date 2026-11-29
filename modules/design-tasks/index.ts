import { createClient } from "@/lib/supabase/client";

export interface CreateDesignTaskInput {
  bookingId?: string;
  creativeId?: string;
  title: string;
  campaignName: string;
  clientName: string;
  screenDimensions?: string;
  priority?: "low" | "medium" | "high" | "urgent";
  deadline?: string;
  assignedTo?: string;
  instructions?: string;
  briefJson?: Record<string, any>;
}

export async function createDesignTask(
  input: CreateDesignTaskInput
): Promise<{ ok: boolean; data?: any; error?: string }> {
  const supabase = createClient();
  const {
    data: { user },
  } = await supabase.auth.getUser();

  if (!user) {
    return { ok: false, error: "Authentication required." };
  }

  const { data, error } = await supabase
    .from("design_tasks")
    .insert({
      booking_id: input.bookingId || null,
      creative_id: input.creativeId || null,
      title: input.title,
      campaign_name: input.campaignName,
      client_name: input.clientName,
      screen_dimensions: input.screenDimensions || "1920×1080",
      priority: input.priority || "medium",
      status: "to_do",
      deadline: input.deadline || null,
      assigned_to: input.assignedTo || null,
      assigned_by: user.id,
      instructions: input.instructions || null,
      brief_json: input.briefJson || null,
    })
    .select()
    .single();

  if (error || !data) {
    return { ok: false, error: error?.message || "Failed to create design task." };
  }

  return { ok: true, data };
}

export async function updateDesignTaskStatus(
  taskId: string,
  status: "to_do" | "in_progress" | "in_review" | "done"
): Promise<{ ok: boolean; error?: string }> {
  const supabase = createClient();

  const updatePayload: Record<string, any> = {
    status,
    updated_at: new Date().toISOString(),
  };

  if (status === "done") {
    updatePayload.completed_at = new Date().toISOString();
  }

  const { error } = await supabase
    .from("design_tasks")
    .update(updatePayload)
    .eq("id", taskId);

  if (error) {
    return { ok: false, error: error.message };
  }

  return { ok: true };
}

export async function getDesignTasks(): Promise<any[]> {
  const supabase = createClient();
  const { data, error } = await supabase
    .from("design_tasks")
    .select("*, task_revisions(*)")
    .order("created_at", { ascending: false });

  if (error || !data) {
    return [];
  }

  return data;
}
