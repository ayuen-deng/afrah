import { createClient } from "@/lib/supabase/client";

export interface CreativeUploadInput {
  bookingId: string;
  fileName: string;
  fileUrl: string;
  fileSizeMb: number;
  assetType: "image" | "video";
  resolution: string;
  durationSeconds?: number;
}

export interface ReviewCreativeInput {
  creativeId: string;
  status: "approved" | "revision_requested" | "rejected";
  rejectionReason?: string;
  revisionNotes?: string;
}

export async function uploadCreative(
  input: CreativeUploadInput
): Promise<{ ok: boolean; data?: any; error?: string }> {
  const supabase = createClient();
  const {
    data: { user },
  } = await supabase.auth.getUser();

  if (!user) {
    return { ok: false, error: "Authentication required." };
  }

  const { data, error } = await supabase
    .from("creatives")
    .insert({
      booking_id: input.bookingId,
      customer_id: user.id,
      file_name: input.fileName,
      file_url: input.fileUrl,
      file_size_mb: input.fileSizeMb,
      asset_type: input.assetType,
      resolution: input.resolution,
      duration_seconds: input.durationSeconds || null,
      status: "pending_review",
    })
    .select()
    .single();

  if (error || !data) {
    return { ok: false, error: error?.message || "Failed to upload creative." };
  }

  return { ok: true, data };
}

export async function reviewCreative(
  input: ReviewCreativeInput
): Promise<{ ok: boolean; data?: any; error?: string }> {
  const supabase = createClient();

  const { data, error } = await supabase.rpc("review_creative", {
    p_creative_id: input.creativeId,
    p_status: input.status,
    p_rejection_reason: input.rejectionReason || null,
    p_revision_notes: input.revisionNotes || null,
  });

  if (error || !data) {
    return { ok: false, error: error?.message || "Review action failed." };
  }

  return { ok: true, data };
}

export async function getCreativesForReview(): Promise<any[]> {
  const supabase = createClient();
  const { data, error } = await supabase
    .from("creatives")
    .select("*, bookings(*, screens(*)), profiles(*)")
    .order("created_at", { ascending: false });

  if (error || !data) {
    return [];
  }

  return data;
}
