import { NextRequest, NextResponse } from "next/server";
import { z } from "zod";
import { createClient } from "@/lib/supabase/server";

const createFaultSchema = z.object({
  screen_id: z.string().uuid(),
  title: z.string().min(3),
  description: z.string().min(5),
  severity: z.enum(["low", "medium", "high", "critical"]).default("medium"),
  photo_url: z.string().url().optional(),
});

const assignFaultSchema = z.object({
  fault_id: z.string().uuid(),
  technician_id: z.string().uuid(),
});

export async function GET(req: NextRequest) {
  const supabase = createClient();
  const { data: userRes, error: userErr } = await supabase.auth.getUser();

  if (userErr || !userRes.user) {
    return NextResponse.json({ error: "Unauthorized" }, { status: 401 });
  }

  const { searchParams } = new URL(req.url);
  const status = searchParams.get("status");
  const screenId = searchParams.get("screen_id");

  let query = supabase
    .from("screen_faults")
    .select("*, screen:screens(name, location_name), assigned:profiles!assigned_technician(full_name, phone)")
    .order("created_at", { ascending: false });

  if (status) {
    query = query.eq("status", status);
  }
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
    const parsed = createFaultSchema.parse(body);

    const { data, error } = await supabase
      .from("screen_faults")
      .insert({
        ...parsed,
        reported_by: userRes.user.id,
        status: "reported",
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

export async function PATCH(req: NextRequest) {
  const supabase = createClient();
  const { data: userRes, error: userErr } = await supabase.auth.getUser();

  if (userErr || !userRes.user) {
    return NextResponse.json({ error: "Unauthorized" }, { status: 401 });
  }

  try {
    const body = await req.json();
    const { fault_id, technician_id } = assignFaultSchema.parse(body);

    const { data, error } = await supabase.rpc("assign_fault_to_technician", {
      p_fault_id: fault_id,
      p_technician_id: technician_id,
    });

    if (error) {
      return NextResponse.json({ error: error.message }, { status: 403 });
    }

    return NextResponse.json({ data });
  } catch (err: unknown) {
    const message = err instanceof Error ? err.message : "Invalid payload";
    return NextResponse.json({ error: message }, { status: 400 });
  }
}
