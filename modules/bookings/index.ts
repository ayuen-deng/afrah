import { createClient } from "@/lib/supabase/client";
import { calculateBookingPrice, type PricingInput } from "@/modules/pricing";

export interface BookingHoldResult {
  bookingId: string;
  ref: string;
  expiresAt: string;
}

export async function createHold(
  screenId: string,
  startTime: string,
  endTime: string,
  pricingInput: PricingInput,
  specialInstructions?: string
): Promise<{ ok: boolean; data?: BookingHoldResult; error?: string }> {
  const supabase = createClient();
  const pricing = calculateBookingPrice(pricingInput);

  const { data, error } = await supabase.rpc("create_booking_hold", {
    p_screen_id: screenId,
    p_start_time: startTime,
    p_end_time: endTime,
    p_base_price: pricing.basePrice,
    p_location_multiplier: pricing.locationMultiplier,
    p_daypart_multiplier: pricing.daypartMultiplier,
    p_subtotal: pricing.subtotal,
    p_vat_amount: pricing.vatAmount,
    p_total_amount: pricing.totalAmount,
    p_special_instructions: specialInstructions || null,
  });

  if (error || !data) {
    return {
      ok: false,
      error: error?.message || "Failed to create booking hold.",
    };
  }

  return {
    ok: true,
    data: {
      bookingId: data.booking_id,
      ref: data.ref,
      expiresAt: data.expires_at,
    },
  };
}
