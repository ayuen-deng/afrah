import { NextResponse } from "next/server";
import { z } from "zod";
import { createClient } from "@/lib/supabase/server";
import { roleHome, type Role } from "@/lib/roles";

const schema = z.object({
  email: z.string().email(),
  password: z.string().min(1),
});

export async function POST(request: Request) {
  const body = await request.json().catch(() => null);
  const parsed = schema.safeParse(body);
  if (!parsed.success) {
    return NextResponse.json(
      { ok: false, error: "Invalid email or password." },
      { status: 400 }
    );
  }

  const supabase = createClient();
  const { data: authData, error: authError } =
    await supabase.auth.signInWithPassword({
      email: parsed.data.email,
      password: parsed.data.password,
    });

  if (authError || !authData.user) {
    return NextResponse.json(
      { ok: false, error: authError?.message || "Authentication failed." },
      { status: 401 }
    );
  }

  const { data: profile } = await supabase
    .from("profiles")
    .select("role")
    .eq("id", authData.user.id)
    .single();

  const role = (profile?.role as Role) || "customer";
  const redirectTo = roleHome[role] || "/";

  return NextResponse.json({ ok: true, role, redirectTo });
}
