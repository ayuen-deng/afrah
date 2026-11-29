import { NextResponse } from "next/server";
import { z } from "zod";
import { initiatePesapalPayment } from "@/modules/finance";
import { getSessionUser } from "@/lib/auth";

const schema = z.object({
  bookingId: z.string().uuid(),
  amount: z.number().positive(),
  description: z.string().default("DOOH Screen Booking"),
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

  const { bookingId, amount, description } = parsed.data;

  const result = await initiatePesapalPayment({
    bookingId,
    amount,
    email: session.user.email || "customer@afrahmedia.ug",
    phone: session.profile.phone || "+256700000000",
    description,
  });

  if (!result.ok) {
    return NextResponse.json({ ok: false, error: result.error }, { status: 400 });
  }

  return NextResponse.json({ ok: true, data: result.data });
}
