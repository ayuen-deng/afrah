import { NextRequest, NextResponse } from "next/server";
import { z } from "zod";
import { createClient } from "@/lib/supabase/server";

const playoutLogSchema = z.object({
  screen_id: z.string().uuid(),
  creative_id: z.string().uuid(),
  booking_id: z.string().uuid().optional(),
  duration_played_seconds: z.number().int().positive(),
  status: z.enum(["success", "interrupted", "failed"]).default("success"),
  device_hardware_id: z.string().optional(),
  captured_frame_url: z.string().url().optional(),
});

export async function POST(req: NextRequest) {
  const supabase = createClient();
  const { data: userRes, error: userErr } = await supabase.auth.getUser();

  if (userErr || !userRes.user) {
    return NextResponse.json({ error: "Unauthorized" }, { status: 401 });
  }

  try {
    const body = await req.json();
    const parsed = playoutLogSchema.parse(body);

    const { data, error } = await supabase.rpc("log_playout_event", {
      p_screen_id: parsed.screen_id,
      p_creative_id: parsed.creative_id,
      p_booking_id: parsed.booking_id || null,
      p_duration: parsed.duration_played_seconds,
      p_status: parsed.status,
      p_hardware_id: parsed.device_hardware_id || null,
      p_captured_frame: parsed.captured_frame_url || null,
    });

    if (error) {
      return NextResponse.json({ error: error.message }, { status: 400 });
    }

    return NextResponse.json({ data }, { status: 201 });
  } catch (err: unknown) {
    const message = err instanceof Error ? err.message : "Invalid payload";
    return NextResponse.json({ error: message }, { status: 400 });
  }
}
