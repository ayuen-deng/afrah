import { NextResponse } from "next/server";
import { z } from "zod";
import { createClient } from "@/lib/supabase/server";
import { roleHome } from "@/lib/roles";

const schema = z
  .object({
    fullName: z.string().min(2),
    email: z.string().email(),
    phone: z.string().min(7),
    password: z.string().min(8),
    confirmPassword: z.string().min(8),
    terms: z.boolean(),
  })
  .superRefine((data, ctx) => {
    if (data.password !== data.confirmPassword) {
      ctx.addIssue({
        code: "custom",
        path: ["confirmPassword"],
        message: "Passwords do not match.",
      });
    }
    if (!data.terms) {
      ctx.addIssue({
        code: "custom",
        path: ["terms"],
        message: "You must accept the terms.",
      });
    }
  });

export async function POST(request: Request) {
  const body = await request.json().catch(() => null);
  const parsed = schema.safeParse(body);
  if (!parsed.success) {
    return NextResponse.json(
      { ok: false, error: parsed.error.issues[0]?.message || "Invalid submission." },
      { status: 400 }
    );
  }

  const { email, password, fullName, phone } = parsed.data;
  const supabase = createClient();

  const { data: authData, error: authError } = await supabase.auth.signUp({
    email,
    password,
    options: {
      data: {
        full_name: fullName,
        phone,
      },
    },
  });

  if (authError || !authData.user) {
    return NextResponse.json(
      { ok: false, error: authError?.message || "Failed to create account." },
      { status: 400 }
    );
  }

  const role = "customer";
  const redirectTo = `${roleHome.customer}/onboarding`;

  return NextResponse.json({ ok: true, role, redirectTo });
}
