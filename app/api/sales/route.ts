import { NextResponse } from "next/server";
import { z } from "zod";
import { createLead, createQuote, convertQuoteToBooking } from "@/modules/sales";
import { requireRole } from "@/lib/auth";

const leadSchema = z.object({
  contactName: z.string().min(2),
  companyName: z.string().min(2),
  email: z.string().email().optional(),
  phone: z.string().optional(),
  dealValue: z.number().nonnegative().optional(),
  notes: z.string().optional(),
});

const quoteSchema = z.object({
  leadId: z.string().uuid().optional(),
  customerId: z.string().uuid().optional(),
  screenId: z.string().uuid(),
  startTime: z.string().min(1),
  endTime: z.string().min(1),
  durationHours: z.number().positive(),
  pricePerHour: z.number().positive(),
  locationType: z.string().optional(),
  validDays: z.number().int().positive().optional(),
  notes: z.string().optional(),
});

const convertSchema = z.object({
  quoteId: z.string().uuid(),
  targetCustomerId: z.string().uuid(),
});

export async function POST(request: Request) {
  try {
    await requireRole(["sales_executive", "customer_service_rep", "ceo", "super_admin"]);
  } catch {
    return NextResponse.json({ ok: false, error: "Unauthorized" }, { status: 403 });
  }

  const body = await request.json().catch(() => null);
  const action = body?.action;

  if (action === "create_quote") {
    const parsed = quoteSchema.safeParse(body.payload);
    if (!parsed.success) {
      return NextResponse.json(
        { ok: false, error: parsed.error.issues[0]?.message || "Invalid payload." },
        { status: 400 }
      );
    }
    const result = await createQuote(parsed.data);
    return NextResponse.json(result, { status: result.ok ? 200 : 400 });
  }

  if (action === "convert_quote") {
    const parsed = convertSchema.safeParse(body.payload);
    if (!parsed.success) {
      return NextResponse.json(
        { ok: false, error: parsed.error.issues[0]?.message || "Invalid payload." },
        { status: 400 }
      );
    }
    const result = await convertQuoteToBooking(parsed.data.quoteId, parsed.data.targetCustomerId);
    return NextResponse.json(result, { status: result.ok ? 200 : 400 });
  }

  // Default: create lead
  const parsed = leadSchema.safeParse(body);
  if (!parsed.success) {
    return NextResponse.json(
      { ok: false, error: parsed.error.issues[0]?.message || "Invalid payload." },
      { status: 400 }
    );
  }

  const result = await createLead(parsed.data);
  return NextResponse.json(result, { status: result.ok ? 200 : 400 });
}
