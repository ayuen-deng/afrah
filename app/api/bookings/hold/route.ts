import { NextResponse } from "next/server";
import { z } from "zod";
import { createHold } from "@/modules/bookings";
import { getSessionUser } from "@/lib/auth";

const schema = z.object({
  screenId: z.string().uuid(),
  startTime: z.string().min(1),
  endTime: z.string().min(1),
  pricePerHour: z.number().positive(),
  locationType: z.string().default("cbd"),
  durationHours: z.number().positive(),
  specialInstructions: z.string().optional(),
});

export async function POST(request: Request) {
  const session = await getSessionUser();
  if (!session) {
    return NextResponse.json({ ok: false, error: "Unauthorized" }, { status: 401 });
  }

  const body = await request.json().catch(() => null);
  const parsed = schema.safeParse(body);
  if (!parsed.success) {
    return NextResponse.json(
      { ok: false, error: parsed.error.issues[0]?.message || "Invalid payload." },
      { status: 400 }
    );
  }

  const {
    screenId,
    startTime,
    endTime,
    pricePerHour,
    locationType,
    durationHours,
    specialInstructions,
  } = parsed.data;

  const result = await createHold(
    screenId,
    startTime,
    endTime,
    {
      pricePerHour,
      locationType,
      startTime,
      endTime,
      durationHours,
    },
    specialInstructions
  );

  if (!result.ok) {
    return NextResponse.json({ ok: false, error: result.error }, { status: 409 });
  }

  return NextResponse.json({ ok: true, data: result.data });
}
