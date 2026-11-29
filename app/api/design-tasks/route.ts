import { NextResponse } from "next/server";
import { z } from "zod";
import { createDesignTask, updateDesignTaskStatus } from "@/modules/design-tasks";
import { requireRole } from "@/lib/auth";

const createSchema = z.object({
  bookingId: z.string().uuid().optional(),
  creativeId: z.string().uuid().optional(),
  title: z.string().min(2),
  campaignName: z.string().min(2),
  clientName: z.string().min(2),
  screenDimensions: z.string().optional(),
  priority: z.enum(["low", "medium", "high", "urgent"]).optional(),
  deadline: z.string().optional(),
  assignedTo: z.string().uuid().optional(),
  instructions: z.string().optional(),
  briefJson: z.record(z.string(), z.any()).optional(),
});

const updateSchema = z.object({
  taskId: z.string().uuid(),
  status: z.enum(["to_do", "in_progress", "in_review", "done"]),
});

export async function POST(request: Request) {
  try {
    await requireRole(["head_of_design", "designer", "super_admin"]);
  } catch {
    return NextResponse.json({ ok: false, error: "Unauthorized" }, { status: 403 });
  }

  const body = await request.json().catch(() => null);
  const parsed = createSchema.safeParse(body);
  if (!parsed.success) {
    return NextResponse.json(
      { ok: false, error: parsed.error.issues[0]?.message || "Invalid payload." },
      { status: 400 }
    );
  }

  const result = await createDesignTask(parsed.data);

  if (!result.ok) {
    return NextResponse.json({ ok: false, error: result.error }, { status: 400 });
  }

  return NextResponse.json({ ok: true, data: result.data });
}

export async function PATCH(request: Request) {
  try {
    await requireRole(["head_of_design", "designer", "super_admin"]);
  } catch {
    return NextResponse.json({ ok: false, error: "Unauthorized" }, { status: 403 });
  }

  const body = await request.json().catch(() => null);
  const parsed = updateSchema.safeParse(body);
  if (!parsed.success) {
    return NextResponse.json(
      { ok: false, error: parsed.error.issues[0]?.message || "Invalid payload." },
      { status: 400 }
    );
  }

  const result = await updateDesignTaskStatus(parsed.data.taskId, parsed.data.status);

  if (!result.ok) {
    return NextResponse.json({ ok: false, error: result.error }, { status: 400 });
  }

  return NextResponse.json({ ok: true });
}
