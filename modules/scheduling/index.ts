import { createClient } from "@/lib/supabase/client";

export interface CreatePlaylistPayload {
  screen_id: string;
  name: string;
  loop_interval_seconds?: number;
}

export interface PlaylistItemPayload {
  playlist_id: string;
  creative_id: string;
  booking_id?: string;
  position: number;
  duration_seconds: number;
  mode?: "loop" | "time_targeted" | "takeover" | "emergency";
}

export interface PlayoutLogPayload {
  screen_id: string;
  creative_id: string;
  booking_id?: string;
  duration_played_seconds: number;
  status: "success" | "interrupted" | "failed";
  device_hardware_id?: string;
  captured_frame_url?: string;
}

export async function createPlaylist(
  payload: CreatePlaylistPayload
): Promise<{ ok: boolean; data?: any; error?: string }> {
  const supabase = createClient();
  const { data: userRes, error: userErr } = await supabase.auth.getUser();

  if (userErr || !userRes.user) {
    return { ok: false, error: "Unauthenticated." };
  }

  const { data, error } = await supabase
    .from("playlists")
    .insert({
      screen_id: payload.screen_id,
      name: payload.name,
      loop_interval_seconds: payload.loop_interval_seconds || 60,
      created_by: userRes.user.id,
      status: "draft",
    })
    .select()
    .single();

  if (error) {
    return { ok: false, error: error.message };
  }

  return { ok: true, data };
}

export async function addPlaylistItem(
  item: PlaylistItemPayload
): Promise<{ ok: boolean; data?: any; error?: string }> {
  const supabase = createClient();

  const { data, error } = await supabase
    .from("playlist_items")
    .insert({
      playlist_id: item.playlist_id,
      creative_id: item.creative_id,
      booking_id: item.booking_id || null,
      position: item.position,
      duration_seconds: item.duration_seconds,
      mode: item.mode || "loop",
      is_active: true,
    })
    .select()
    .single();

  if (error) {
    return { ok: false, error: error.message };
  }

  return { ok: true, data };
}

export async function recordPlayoutEvent(
  log: PlayoutLogPayload
): Promise<{ ok: boolean; data?: any; error?: string }> {
  const supabase = createClient();

  const { data, error } = await supabase.rpc("log_playout_event", {
    p_screen_id: log.screen_id,
    p_creative_id: log.creative_id,
    p_booking_id: log.booking_id || null,
    p_duration: log.duration_played_seconds,
    p_status: log.status,
    p_hardware_id: log.device_hardware_id || null,
    p_captured_frame: log.captured_frame_url || null,
  });

  if (error) {
    return { ok: false, error: error.message };
  }

  return { ok: true, data };
}
