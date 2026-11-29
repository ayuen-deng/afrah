import { createClient } from "@/lib/supabase/client";
import { calculateBookingPrice } from "@/modules/pricing";

export interface CreateLeadInput {
  contactName: string;
  companyName: string;
  email?: string;
  phone?: string;
  dealValue?: number;
  notes?: string;
}

export interface CreateQuoteInput {
  leadId?: string;
  customerId?: string;
  screenId: string;
  startTime: string;
  endTime: string;
  durationHours: number;
  pricePerHour: number;
  locationType?: string;
  validDays?: number;
  notes?: string;
}

export async function createLead(
  input: CreateLeadInput
): Promise<{ ok: boolean; data?: any; error?: string }> {
  const supabase = createClient();
  const {
    data: { user },
  } = await supabase.auth.getUser();

  const { data, error } = await supabase
    .from("leads")
    .insert({
      assigned_to: user?.id || null,
      contact_name: input.contactName,
      company_name: input.companyName,
      email: input.email || null,
      phone: input.phone || null,
      stage: "new_lead",
      deal_value: input.dealValue || 0,
      notes: input.notes || null,
    })
    .select()
    .single();

  if (error || !data) {
    return { ok: false, error: error?.message || "Failed to create lead." };
  }

  return { ok: true, data };
}

export async function createQuote(
  input: CreateQuoteInput
): Promise<{ ok: boolean; data?: any; error?: string }> {
  const supabase = createClient();
  const {
    data: { user },
  } = await supabase.auth.getUser();

  if (!user) {
    return { ok: false, error: "Authentication required." };
  }

  const pricing = calculateBookingPrice({
    pricePerHour: input.pricePerHour,
    locationType: input.locationType || "cbd",
    startTime: input.startTime,
    endTime: input.endTime,
    durationHours: input.durationHours,
  });

  const quoteNumber = `QT-${new Date().getFullYear()}-${Math.random()
    .toString(36)
    .substring(2, 8)
    .toUpperCase()}`;

  const validUntil = new Date();
  validUntil.setDate(validUntil.getDate() + (input.validDays || 14));

  const { data, error } = await supabase
    .from("quotes")
    .insert({
      quote_number: quoteNumber,
      lead_id: input.leadId || null,
      customer_id: input.customerId || null,
      screen_id: input.screenId,
      created_by: user.id,
      start_time: input.startTime,
      end_time: input.endTime,
      duration_hours: input.durationHours,
      base_price: pricing.basePrice,
      location_multiplier: pricing.locationMultiplier,
      daypart_multiplier: pricing.daypartMultiplier,
      subtotal: pricing.subtotal,
      vat_amount: pricing.vatAmount,
      total_amount: pricing.totalAmount,
      status: "draft",
      valid_until: validUntil.toISOString().split("T")[0],
      notes: input.notes || null,
    })
    .select()
    .single();

  if (error || !data) {
    return { ok: false, error: error?.message || "Failed to create quote." };
  }

  return { ok: true, data };
}

export async function convertQuoteToBooking(
  quoteId: string,
  targetCustomerId: string
): Promise<{ ok: boolean; data?: any; error?: string }> {
  const supabase = createClient();

  const { data, error } = await supabase.rpc("convert_quote_to_booking", {
    p_quote_id: quoteId,
    p_target_customer_id: targetCustomerId,
  });

  if (error || !data) {
    return { ok: false, error: error?.message || "Failed to convert quote." };
  }

  return { ok: true, data };
}
