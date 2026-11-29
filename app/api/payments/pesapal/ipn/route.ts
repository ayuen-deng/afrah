import { NextResponse } from "next/server";
import { processPaymentConfirmation } from "@/modules/finance";
import { createAdminClient } from "@/lib/supabase/admin";

export async function POST(request: Request) {
  const body = await request.json().catch(() => null);

  const trackingId = body?.OrderTrackingId || body?.orderTrackingId;
  const merchantRef = body?.OrderMerchantReference || body?.merchantReference;
  const bookingId = body?.bookingId;

  if (!trackingId || !merchantRef) {
    return NextResponse.json({ error: "Missing required tracking parameters." }, { status: 400 });
  }

  // Idempotency check via webhook_events
  const supabaseAdmin = createAdminClient();
  const idempotencyKey = `PESAPAL-${trackingId}`;

  const { error: eventError } = await supabaseAdmin
    .from("webhook_events")
    .insert({
      provider: "pesapal",
      idempotency_key: idempotencyKey,
      event_type: "payment_completed",
      payload: body,
    });

  if (eventError) {
    // Already processed this IPN event
    return NextResponse.json({ status: "already_processed" });
  }

  const result = await processPaymentConfirmation(
    bookingId,
    trackingId,
    merchantRef,
    "pesapal"
  );

  if (!result.ok) {
    return NextResponse.json({ error: result.error }, { status: 500 });
  }

  return NextResponse.json({ ok: true, data: result.data });
}
