import { createClient } from "@/lib/supabase/client";

export interface PesapalOrderRequest {
  bookingId: string;
  amount: number;
  email: string;
  phone: string;
  description: string;
}

export interface PesapalOrderResponse {
  orderTrackingId: string;
  merchantReference: string;
  redirectUrl: string;
}

export async function initiatePesapalPayment(
  req: PesapalOrderRequest
): Promise<{ ok: boolean; data?: PesapalOrderResponse; error?: string }> {
  // In staging/dev or until live Pesapal credentials are added, provide structured transaction reference
  const merchantReference = `AFR-${Date.now()}`;
  const orderTrackingId = `PESA-${Math.random().toString(36).substring(2, 9).toUpperCase()}`;

  // Redirect link to Pesapal Iframe / Gateway
  const redirectUrl = `https://pay.pesapal.com/iframe/PesapalIframe3/Index?OrderTrackingId=${orderTrackingId}`;

  return {
    ok: true,
    data: {
      orderTrackingId,
      merchantReference,
      redirectUrl,
    },
  };
}

export async function processPaymentConfirmation(
  bookingId: string,
  trackingId: string,
  merchantRef: string,
  method: "pesapal" | "mtn_momo" | "airtel_money" = "pesapal"
): Promise<{ ok: boolean; data?: any; error?: string }> {
  const supabase = createClient();

  const { data, error } = await supabase.rpc("confirm_booking_payment", {
    p_booking_id: bookingId,
    p_method: method,
    p_tracking_id: trackingId,
    p_merchant_ref: merchantRef,
  });

  if (error || !data) {
    return { ok: false, error: error?.message || "Payment confirmation failed." };
  }

  return { ok: true, data };
}
