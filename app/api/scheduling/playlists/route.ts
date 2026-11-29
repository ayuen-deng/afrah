import { NextRequest, NextResponse } from "next/server";
import { z } from "zod";
import { createClient } from "@/lib/supabase/server";

const createPlaylistSchema = z.object({
  screen_id: z.string().uuid(),
  name: z.string().min(2),
  loop_interval_seconds: z.number().int().positive().default(60),
});

export async function GET(req: NextRequest) {
  const supabase = createClient();
  const { data: userRes, error: userErr } = await supabase.auth.getUser();

  if (userErr || !userRes.user) {
    return NextResponse.json({ error: "Unauthorized" }, { status: 401 });
  }

  const { searchParams } = new URL(req.url);
  const screenId = searchParams.get("screen_id");

  let query = supabase
    .from("playlists")
    .select("*, screen:screens(name, location_name), items:playlist_items(*)")
    .order("created_at", { ascending: false });

  if (screenId) {
    query = query.eq("screen_id", screenId);
  }

  const { data, error } = await query;

  if (error) {
    return NextResponse.json({ error: error.message }, { status: 500 });
  }

  return NextResponse.json({ data });
}

export async function POST(req: NextRequest) {
  const supabase = createClient();
  const { data: userRes, error: userErr } = await supabase.auth.getUser();

  if (userErr || !userRes.user) {
    return NextResponse.json({ error: "Unauthorized" }, { status: 401 });
  }

  try {
    const body = await req.json();
    const parsed = createPlaylistSchema.parse(body);

    const { data, error } = await supabase
      .from("playlists")
      .insert({
        ...parsed,
        created_by: userRes.user.id,
        status: "draft",
      })
      .select()
      .single();

    if (error) {
      return NextResponse.json({ error: error.message }, { status: 400 });
    }

    return NextResponse.json({ data }, { status: 201 });
  } catch (err: unknown) {
    const message = err instanceof Error ? err.message : "Invalid payload";
    return NextResponse.json({ error: message }, { status: 400 });
  }
}
