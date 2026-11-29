import { NextRequest, NextResponse } from "next/server";
import { z } from "zod";
import { createClient } from "@/lib/supabase/server";

const createExpenseSchema = z.object({
  category: z.enum([
    "screen_maintenance",
    "electricity",
    "internet",
    "office_supplies",
    "marketing",
    "legal_and_compliance",
    "transport",
    "miscellaneous",
  ]),
  description: z.string().min(3),
  amount: z.number().int().positive(),
  vendor_name: z.string().min(2),
  invoice_number: z.string().optional(),
  receipt_url: z.string().url().optional(),
  notes: z.string().optional(),
});

const updateExpenseStatusSchema = z.object({
  expense_id: z.string().uuid(),
  status: z.enum(["approved", "rejected", "paid"]),
});

export async function GET(req: NextRequest) {
  const supabase = createClient();
  const { data: userRes, error: userErr } = await supabase.auth.getUser();

  if (userErr || !userRes.user) {
    return NextResponse.json({ error: "Unauthorized" }, { status: 401 });
  }

  const { searchParams } = new URL(req.url);
  const status = searchParams.get("status");

  let query = supabase
    .from("expenses")
    .select("*, submitted_by_profile:profiles!submitted_by(full_name, email)")
    .order("created_at", { ascending: false });

  if (status) {
    query = query.eq("status", status);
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
    const parsed = createExpenseSchema.parse(body);

    const { data, error } = await supabase
      .from("expenses")
      .insert({
        ...parsed,
        submitted_by: userRes.user.id,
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
    const { expense_id, status } = updateExpenseStatusSchema.parse(body);

    const { data, error } = await supabase.rpc("approve_expense", {
      p_expense_id: expense_id,
      p_status: status,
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
