import { NextResponse } from "next/server";
import { z } from "zod";
import { reviewCreative } from "@/modules/creatives";
import { requireRole } from "@/lib/auth";

const schema = z.object({
  creativeId: z.string().uuid(),
  status: z.enum(["approved", "revision_requested", "rejected"]),
  rejectionReason: z.string().optional(),
  revisionNotes: z.string().optional(),
});

export async function POST(request: Request) {
  try {
    await requireRole(["head_of_design", "designer", "super_admin"]);
  } catch {
    return NextResponse.json({ ok: false, error: "Unauthorized" }, { status: 403 });
  }

  const body = await request.json().catch(() => null);
  const parsed = schema.safeParse(body);
  if (!parsed.success) {
    return NextResponse.json(
      { ok: false, error: parsed.error.issues[0]?.message || "Invalid payload." },
      { status: 400 }
    );
  }

  const result = await reviewCreative(parsed.data);

  if (!result.ok) {
    return NextResponse.json({ ok: false, error: result.error }, { status: 400 });
  }

  return NextResponse.json({ ok: true, data: result.data });
}
